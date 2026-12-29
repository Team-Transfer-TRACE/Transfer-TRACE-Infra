resource "google_service_account" "deploy" {
  project      = var.project_id
  account_id   = "transfer-trace-deploy"
  display_name = "Transfer Trace GitHub production deployment"
  depends_on   = [time_sleep.api_propagation, time_sleep.deployment_apis]
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = "trace-github"
  display_name              = "Trace GitHub production"
  depends_on                = [time_sleep.api_propagation, time_sleep.deployment_apis]
}

locals {
  github_repository_id = "1513413605"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-actions"
  attribute_mapping = {
    "google.subject"          = "assertion.sub"
    "attribute.repository_id" = "assertion.repository_id"
  }
  attribute_condition = <<-CEL
    assertion.repository_owner_id == '374144821' &&
    assertion.repository_id == '${local.github_repository_id}' &&
    assertion.ref == 'refs/heads/main' &&
    assertion.event_name == 'push' &&
    assertion.environment == 'production' &&
    assertion.workflow_ref == 'Team-Transfer-TRACE/Transfer-TRACE-Server/.github/workflows/trace.yml@refs/heads/main'
  CEL

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# Keep this pool exclusive to the provider above. Principal sets are pool-wide.
resource "google_service_account_iam_member" "github_deploy" {
  service_account_id = google_service_account.deploy.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository_id/${local.github_repository_id}"
  depends_on         = [google_iam_workload_identity_pool_provider.github]
}
