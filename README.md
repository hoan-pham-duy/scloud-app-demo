# Terraform deployment: `scloud.lighthappy.org/terraform-project`

This project deploys a second Flask container to the existing SCloud UHost and
exposes it at:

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

The provider is configured for `https://api.scloudsg.com`, region `vn-sng`, and
zone `vn-sng-01`. Confirm these values against the SCloud console before the
first deployment.

## GitHub Actions behavior

- Pull requests and pushes to `main`: format, initialize, validate, and plan.
- Deployment: **Actions → Terraform — SCloud terraform-project → Run workflow**,
  then enter exactly `apply`. The `production` environment provides an approval
  gate if you configure reviewers in GitHub.

The workflow intentionally has no remote Terraform state backend. Add an
encrypted remote backend before managing long-lived production infrastructure.

## Local check

```bash
cd terraform-project
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

Do not commit `.tfvars`, Terraform state, or any private key.
