variable "scloud_api_endpoint" {
  description = "SCloud UCloud-compatible API endpoint."
  type        = string
  default     = "https://api.scloudsg.com"
}

variable "region" {
  description = "SCloud region containing the target UHost."
  type        = string
  default     = "vn-sng"
}

variable "availability_zone" {
  description = "Availability zone of the existing UHost."
  type        = string
  default     = "vn-sng-01"
}

variable "project_id" {
  description = "SCloud project ID. Provide via TF_VAR_project_id or a GitHub secret."
  type        = string
  sensitive   = true
  default     = "org-fsh1os"
}

variable "uhost_id" {
  description = "Existing UHost ID that serves scloud.lighthappy.org."
  type        = string
  default     = "uhost-1ycysjcfo2l1"
}

variable "server_ip" {
  description = "Public IP of the existing UHost."
  type        = string
  default     = "165.154.229.87"
}

variable "ssh_user" {
  description = "SSH login user on the UHost."
  type        = string
  default     = "ubuntu"
}

variable "ssh_private_key" {
  description = "Private SSH key for GitHub Actions. Never commit this value."
  type        = string
  sensitive   = true
}

variable "enable_deploy" {
  description = "Safety switch. Set true only from the manually-approved deploy workflow."
  type        = bool
  default     = false
}
