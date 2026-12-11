# Access for the Sveltos fleet Google service account, which the Sveltos
# controllers on a management cluster present through GCP Workload Identity to
# manage this GKE cluster on its DNS endpoint, so the registration stores no
# kubeconfig or token.
#
# Like the rest of this module it runs once per project: the project IAM grant
# covers every cluster in the project, and the ClusterRoleBinding goes only to
# the cluster of the caller's default kubernetes provider.

locals {
  sveltos_fleet_access_enabled = var.sveltos_fleet_access.enable
}

# Connect permission on the GKE DNS endpoint (container.clusters.connect).
# roles/container.clusterViewer adds only cluster and project metadata reads and
# no Kubernetes API access, so no custom role is needed in the project.
resource "google_project_iam_member" "sveltos_fleet_connect" {
  count = local.sveltos_fleet_access_enabled ? 1 : 0

  project = var.project_id
  role    = "roles/container.clusterViewer"
  member  = "serviceAccount:${var.sveltos_fleet_access.service_account_email}"
}

# cluster-admin for the fleet service account, which GKE maps to a User named
# after its email. Created through the caller's default kubernetes provider, so
# it lands in the cluster that provider points at.
resource "kubernetes_cluster_role_binding_v1" "sveltos_fleet_cluster_admin" {
  count = local.sveltos_fleet_access_enabled ? 1 : 0

  metadata {
    name = var.sveltos_fleet_access.cluster_role_binding_name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }

  subject {
    api_group = "rbac.authorization.k8s.io"
    kind      = "User"
    name      = var.sveltos_fleet_access.service_account_email
    namespace = ""
  }
}
