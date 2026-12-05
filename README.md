# Terraform deployment: UHost to US3 upload demo

This project deploys a Flask upload application to the existing SCloud UHost.
Users upload a file to Flask; Flask stores it in a **private US3 bucket** via
the S3-compatible API. The application is exposed at:

`https://scloud.lighthappy.org/terraform-project/`

It **does not create or destroy the existing UHost**. Terraform uses the
official `ucloud/ucloud` provider to validate the target UHost, then uses SSH
provisioners to deliver the small application and Nginx route. This is suitable
for the hands-on demo; for production, use a build artifact/image registry and
an immutable deployment strategy.

## Required GitHub secrets

Add these repository or `production` environment secrets:

| Secret | Value |
|---|---|
| `SCLOUD_PUBLIC_KEY` | SCloud API public key |
| `SCLOUD_PRIVATE_KEY` | SCloud API private key |
| `SCLOUD_PROJECT_ID` | SCloud project ID (optional here; default is `org-fsh1os`) |
| `UHOST_SSH_PRIVATE_KEY` | SSH private key for the `ubuntu` user on the UHost |
| `US3_ENDPOINT` | S3 endpoint shown by US3 Console for the selected region |
| `US3_REGION` | US3 region, e.g. `vn-sng` only when confirmed by Console |
| `US3_BUCKET` | Existing private US3 bucket name |
| `US3_ACCESS_KEY` | Scoped US3 Token access key for this bucket |
| `US3_SECRET_KEY` | Scoped US3 Token secret key for this bucket |
| `UPLOAD_PASSWORD` | Strong random password for the HTTPS demo (username `demo`) |

The provider is configured for `https://api.scloudsg.com`, region `vn-sng`, and
zone `vn-sng-01`. Confirm these values against the SCloud console before the
first deployment.

## GitHub Actions behavior

- Pull requests: format, initialize and validate. Pushes to `main` also run an authenticated SCloud plan.
- Deployment: **Actions → Terraform — SCloud terraform-project → Run workflow**,
  then enter exactly `apply`. The `production` environment provides an approval
  gate if you configure reviewers in GitHub.

The workflow intentionally has no remote Terraform state backend. Add an
encrypted remote backend before managing long-lived production infrastructure.

## US3 security and limits

- Deployment requires Docker Compose 2.30 or newer on UHost.

- Create the bucket and a **scoped Token** in US3 Console before deploying.
  Do not inject the SCloud account API key into the application container.
- Keep the bucket private. The application generates download links that expire
  after ten minutes.
- The demo limits the multipart HTTP request to 32 MiB, including form overhead. For larger files, use browser-to-US3
  multipart uploads with a narrowly scoped pre-signed policy.
- US3 uses S3 Signature V4 and path-style access. Take the exact endpoint from
  the US3 console instead of guessing an endpoint.

## Local check

```bash
cd terraform-project
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

Do not commit `.tfvars`, Terraform state, or any private key.
