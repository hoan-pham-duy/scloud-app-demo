#!/usr/bin/env bash
set -euo pipefail

APP_DIR=/opt/terraform-project
NGINX_SITE=/etc/nginx/sites-available/scloud.lighthappy.org

install -d -m 0755 "$APP_DIR"
rm -rf "$APP_DIR/app"
mv /tmp/terraform-project-app "$APP_DIR/app"

docker compose -f "$APP_DIR/app/docker-compose.yaml" up -d --build

# Preserve the existing root Flask service and ACME challenge route while adding
# the independent /terraform-project endpoint. This assumes the HTTPS site
# created in the preceding SCloud hands-on exercise.
cat > /etc/nginx/snippets/terraform-project.conf <<'EOF'
location = /terraform-project {
    return 301 /terraform-project/;
}
location /terraform-project/ {
    proxy_pass http://127.0.0.1:8001/;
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
  if curl --fail --silent --show-error http://127.0.0.1:8001/ >/dev/null; then
    exit 0
  fi
  sleep 2
done

echo "terraform-project health check did not become ready" >&2
exit 1
