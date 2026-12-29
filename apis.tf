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

# Keep the existing infrastructure's propagation triggers unchanged.
resource "google_project_service" "deployment" {
  for_each = toset([
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
    "oslogin.googleapis.com",
  ])
  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "time_sleep" "deployment_apis" {
  create_duration = "120s"
  triggers = {
    for service, activation in google_project_service.deployment : service => activation.id
  }
}
