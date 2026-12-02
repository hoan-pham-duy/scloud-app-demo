output "target_uhost" {
  description = "UHost resolved by the SCloud provider."
  value       = try(data.ucloud_instances.target.instances[0].id, null)
}

output "terraform_project_url" {
  description = "Endpoint deployed when enable_deploy=true."
  value       = "https://scloud.lighthappy.org/terraform-project"
}
