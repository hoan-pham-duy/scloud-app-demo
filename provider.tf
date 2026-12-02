provider "ucloud" {
  # SCloud exposes the UCloud-compatible API at this endpoint.
  base_url   = var.scloud_api_endpoint
  region     = var.region
  project_id = var.project_id
}
