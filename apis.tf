locals {
  required_services = toset([
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "sqladmin.googleapis.com",
    "servicenetworking.googleapis.com",
    "iam.googleapis.com",
    "iap.googleapis.com",
  ])
}

resource "google_project_service" "required" {
  for_each           = local.required_services
  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# Service Usage can report an API enabled before it accepts resource requests.
resource "time_sleep" "api_propagation" {
  create_duration = "120s"
  triggers = {
    for service, activation in google_project_service.required : service => activation.id
  }
}
