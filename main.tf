# Read the target UHost from SCloud to make wrong-region / wrong-host errors visible
# during plan. The UHost itself was created manually and is not recreated by this repo.
data "ucloud_instances" "target" {
  availability_zone = var.availability_zone
  ids               = [var.uhost_id]
}

# Terraform is used here as the deployment orchestrator for an existing UHost.
# It copies an isolated Flask service and updates the Nginx route /terraform-project.
resource "terraform_data" "deploy_terraform_project" {
  count = var.enable_deploy ? 1 : 0

  triggers_replace = [
    filesha256("${path.module}/app/app.py"),
    filesha256("${path.module}/app/Dockerfile"),
    filesha256("${path.module}/app/requirements.txt"),
    filesha256("${path.module}/app/docker-compose.yaml"),
    filesha256("${path.module}/scripts/deploy-remote.sh"),
  ]

  connection {
    type        = "ssh"
    host        = var.server_ip
    user        = var.ssh_user
    private_key = var.ssh_private_key
  }

  provisioner "remote-exec" {
    inline = [
      "rm -rf /tmp/terraform-project-app",
      "mkdir -m 0700 /tmp/terraform-project-app",
    ]
  }

  provisioner "file" {
    source      = "${path.module}/app/"
    destination = "/tmp/terraform-project-app/"
  }

  provisioner "file" {
    source      = "${path.module}/scripts/deploy-remote.sh"
    destination = "/tmp/terraform-project-deploy.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/terraform-project-deploy.sh",
      "sudo /tmp/terraform-project-deploy.sh",
    ]
  }
}
