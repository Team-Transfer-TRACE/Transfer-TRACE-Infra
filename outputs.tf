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
