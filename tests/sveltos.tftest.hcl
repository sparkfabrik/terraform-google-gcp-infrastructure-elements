# Runs with mocked providers, so it creates nothing and needs no credentials.
# Requires Terraform 1.7 or later: `terraform init && terraform test`.

mock_provider "google" {}
mock_provider "kubernetes" {}

variables {
  project_id = "example-project"
}

run "default_creates_nothing" {
  command = plan
  assert {
    condition     = length(google_project_iam_member.sveltos_fleet_connect) == 0 && length(kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin) == 0
    error_message = "disabled by default must create nothing"
  }
  assert {
    condition     = output.sveltos_fleet_cluster_role_binding_name == null
    error_message = "output must be null when disabled"
  }
}

run "enabled_grants" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = true, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com" }
  }
  assert {
    condition     = google_project_iam_member.sveltos_fleet_connect[0].role == "roles/container.clusterViewer" && google_project_iam_member.sveltos_fleet_connect[0].member == "serviceAccount:sveltos-fleet@example-project.iam.gserviceaccount.com" && google_project_iam_member.sveltos_fleet_connect[0].project == "example-project"
    error_message = "wrong IAM member"
  }
  assert {
    condition     = kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin[0].metadata[0].name == "sveltos-fleet-cluster-admin" && kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin[0].role_ref[0].name == "cluster-admin" && kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin[0].subject[0].kind == "User" && kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin[0].subject[0].name == "sveltos-fleet@example-project.iam.gserviceaccount.com"
    error_message = "wrong binding"
  }
}

run "custom_binding_name" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = true, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com", cluster_role_binding_name = "fleet-admin" }
  }
  assert {
    condition     = kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin[0].metadata[0].name == "fleet-admin"
    error_message = "custom name ignored"
  }
}

run "missing_email_rejected" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = true }
  }
  expect_failures = [var.sveltos_fleet_access]
}

run "non_sa_email_rejected" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = true, service_account_email = "someone@example.com" }
  }
  expect_failures = [var.sveltos_fleet_access]
}

run "null_enable_rejected" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = null, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com" }
  }
  expect_failures = [var.sveltos_fleet_access]
}

run "empty_binding_name_rejected" {
  command = plan
  variables {
    sveltos_fleet_access = { enable = true, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com", cluster_role_binding_name = "" }
  }
  expect_failures = [var.sveltos_fleet_access]
}
