variable "project_id" {
  type        = string
  description = "GCP project ID for the infrastructure."
}

variable "region" {
  type        = string
  description = "GCP region for the subnet, static IP, and Cloud SQL instance."
  default     = "asia-northeast3"
}

variable "zone" {
  type        = string
  description = "GCP zone for the VM; it must belong to the selected region."
  default     = "asia-northeast3-a"
}

variable "vm_name" {
  type        = string
  description = "Name of the Compute Engine VM."
  default     = "transfer-trace-vm"
}

variable "vm_machine_type" {
  type        = string
  description = "Compute Engine machine type."
  default     = "e2-medium"
}

variable "vm_boot_disk_size_gb" {
  type        = number
  description = "Size of the VM boot disk in GB."
  default     = 20
}

variable "subnet_cidr" {
  type        = string
  description = "Primary IPv4 CIDR range of the application subnet."
  default     = "10.10.0.0/24"
}

variable "private_service_cidr_prefix_length" {
  type        = number
  description = "Prefix length of the reserved private service access range."
  default     = 16
}

variable "db_instance_name" {
  type        = string
  description = "Cloud SQL instance name."
  default     = "transfer-trace-postgres"
}

variable "db_tier" {
  type        = string
  description = "Cloud SQL PostgreSQL machine tier."
  default     = "db-f1-micro"
}

variable "db_name" {
  type        = string
  description = "Application database name."
  default     = "transfer_trace"
}

variable "db_user" {
  type        = string
  description = "Application database user name."
  default     = "transfer_trace"
}

variable "db_password" {
  type        = string
  description = "Password for the application database user; set in the local terraform.tfvars."
  sensitive   = true
}

variable "operator_members" {
  type        = set(string)
  description = "IAM members allowed to administer the VM over OS Login and IAP, such as user:ops@example.com or group:ops@example.com."
}
