#!/usr/bin/env bash
set -euo pipefail

APP_DIR=/opt/terraform-project
NGINX_SITE=/etc/nginx/sites-available/scloud.lighthappy.org

install -d -m 0755 "$APP_DIR"
chmod 0600 /tmp/terraform-project-app/.env
rm -rf "$APP_DIR/app"
mv /tmp/terraform-project-app "$APP_DIR/app"

compose=(docker compose --env-file /dev/null -f "$APP_DIR/app/docker-compose.yaml")
"${compose[@]}" build
if ! "${compose[@]}" run --rm --no-deps -T web python -c '
from app import bucket, us3_client

us3_client().list_objects_v2(Bucket=bucket(), Prefix="uploads/", MaxKeys=1)
' >/dev/null 2>&1; then
  echo "US3 preflight failed: check Compose, endpoint, bucket and token permissions" >&2
  exit 1
fi
"${compose[@]}" up -d --no-build

# Preserve the existing root Flask service and ACME challenge route while adding
# the independent /terraform-project endpoint. This assumes the HTTPS site
# created in the preceding SCloud hands-on exercise.
cat > /etc/nginx/snippets/terraform-project.conf <<'EOF'
location = /terraform-project {
    return 301 /terraform-project/;
}
location /terraform-project/ {
    client_max_body_size 32m;
    proxy_pass http://127.0.0.1:8001/;
    proxy_set_header X-Forwarded-Prefix /terraform-project;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
EOF

if ! grep -q 'snippets/terraform-project.conf' "$NGINX_SITE"; then
  # The snippet contains `location` blocks, so it must be included at `server`
  # scope. Add it only to the HTTPS virtual host, preserving HTTP→HTTPS redirect.
  sed -i '/listen 443 ssl;/a\\    include /etc/nginx/snippets/terraform-project.conf;' "$NGINX_SITE"
fi

nginx -t
systemctl reload nginx

# Gunicorn may still be accepting its first connection just after the container
# enters Running. Retry the local health check before reporting deployment failure.
for attempt in {1..10}; do
  if docker exec terraform-project python -c '
import base64
import os
from urllib.request import Request, urlopen

credentials = base64.b64encode(("demo:" + os.environ["UPLOAD_PASSWORD"]).encode()).decode()
request = Request("http://127.0.0.1:8001/", headers={"Authorization": "Basic " + credentials})
with urlopen(request, timeout=20) as response:
    assert response.status == 200
' >/dev/null 2>&1; then
    exit 0
  fi
  sleep 2
done

echo "terraform-project health check did not become ready" >&2
exit 1
