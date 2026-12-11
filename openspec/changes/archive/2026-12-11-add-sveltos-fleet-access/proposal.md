## Why

Sveltos can reach a GKE cluster through GCP Workload Identity, so a registration stores no kubeconfig or ServiceAccount token that expires or drifts. Each cluster then needs the same two grants for the Sveltos fleet service account: connect access to the DNS endpoint and `cluster-admin` inside the cluster. Every GKE infrastructure repository already calls this module, so the grants live here once instead of being copied into each repository.

## What Changes

- Add an opt-in `sveltos_fleet_access` object variable with `enable`, `service_account_email` and an optional `cluster_role_binding_name` (default `sveltos-fleet-cluster-admin`).
- When enabled, grant the service account `roles/container.clusterViewer` on `project_id` and bind it to `cluster-admin` through a ClusterRoleBinding.
- Require the `hashicorp/kubernetes` provider `>= 2.7`.
- Add the feature to `examples/main.tf`.

## Capabilities

### New Capabilities

- `sveltos-fleet-access`: Grants a Sveltos fleet Google service account the access it needs to manage the cluster through Workload Identity.

### Modified Capabilities

<!-- none -->

## Impact

- New file: `sveltos.tf`.
- Modified files: `variables.tf`, `outputs.tf`, `versions.tf`, `examples/main.tf`, `CHANGELOG.md`.
- Callers must have a default `kubernetes` provider configured to enable the feature. With the feature disabled, which is the default, no resource is created.
