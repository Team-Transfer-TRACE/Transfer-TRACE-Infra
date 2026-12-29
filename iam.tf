resource "google_compute_instance_iam_member" "os_admin" {
  for_each = var.operator_members

  project       = var.project_id
  zone          = var.zone
  instance_name = google_compute_instance.app.name
  role          = "roles/compute.osAdminLogin"
  member        = each.value
}

resource "google_iap_tunnel_instance_iam_member" "ssh" {
  for_each = var.operator_members

  project  = var.project_id
  zone     = var.zone
  instance = google_compute_instance.app.name
  role     = "roles/iap.tunnelResourceAccessor"
  member   = each.value
}

resource "google_service_account_iam_member" "vm_user" {
  for_each = var.operator_members

  service_account_id = google_service_account.vm.name
  role               = "roles/iam.serviceAccountUser"
  member             = each.value
}

resource "google_project_iam_custom_role" "vm_project_lookup" {
  role_id     = "transferTraceVmProjectLookup"
  title       = "Transfer Trace VM project lookup"
  description = "Read project metadata and list VM instances for gcloud SSH over IAP."
  permissions = [
    "compute.projects.get",
    "compute.instances.list",
  ]
  project    = var.project_id
  depends_on = [time_sleep.api_propagation]
}

resource "google_project_iam_member" "vm_project_lookup" {
  for_each = var.operator_members

  project = var.project_id
  role    = google_project_iam_custom_role.vm_project_lookup.id
  member  = each.value
}

resource "google_compute_instance_iam_member" "deploy_os_admin" {
  project       = var.project_id
  zone          = var.zone
  instance_name = google_compute_instance.app.name
  role          = "roles/compute.osAdminLogin"
  member        = google_service_account.deploy.member
}

resource "google_iap_tunnel_instance_iam_member" "deploy_ssh" {
  project  = var.project_id
  zone     = var.zone
  instance = google_compute_instance.app.name
  role     = "roles/iap.tunnelResourceAccessor"
  member   = google_service_account.deploy.member

  condition {
    title      = "ssh-only"
    expression = "destination.port == 22"
  }
}

resource "google_service_account_iam_member" "deploy_vm_user" {
  service_account_id = google_service_account.vm.name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.deploy.member
}

resource "google_project_iam_member" "deploy_lookup" {
  project = var.project_id
  role    = google_project_iam_custom_role.vm_project_lookup.id
  member  = google_service_account.deploy.member
}
