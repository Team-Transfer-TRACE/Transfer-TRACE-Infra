output "vm_name" {
  description = "Compute Engine VM name."
  value       = google_compute_instance.app.name
}

output "vm_external_ip" {
  description = "Static external IPv4 address of the VM."
  value       = google_compute_address.app.address
}

output "db_private_ip" {
  description = "Private IPv4 address of the Cloud SQL instance."
  value       = google_sql_database_instance.app.private_ip_address
}

output "gcp_wif_provider" {
  description = "GitHub production GCP_WIF_PROVIDER, including the project number."
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "gcp_deploy_service_account" {
  description = "GitHub production GCP_DEPLOY_SERVICE_ACCOUNT email."
  value       = google_service_account.deploy.email
}

output "vm_instance_id" {
  description = "Numeric VM ID for the gcloud compute.<ID> SSH host alias."
  value       = google_compute_instance.app.instance_id
}
