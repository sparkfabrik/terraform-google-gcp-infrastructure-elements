## 1. Variable and resources

- [x] 1.1 Add the `sveltos_fleet_access` object variable with validation to `variables.tf`
- [x] 1.2 Add `sveltos.tf` with the `roles/container.clusterViewer` project IAM member and the `cluster-admin` ClusterRoleBinding, both gated by `enable`
- [x] 1.3 Add the `sveltos_fleet_cluster_role_binding_name` output
- [x] 1.4 Require `hashicorp/kubernetes >= 2.7` in `versions.tf`

## 2. Examples and docs

- [x] 2.1 Configure a `kubernetes` provider and enable the feature in `examples/main.tf`
- [x] 2.2 Add the change to `CHANGELOG.md`
- [x] 2.3 Regenerate the README with `make generate-docs`

## 3. Validate

- [x] 3.1 Run `terraform fmt -recursive`
- [x] 3.2 Run `terraform validate` on the module and on `examples/`
- [x] 3.3 Run `make lint`
- [x] 3.4 Plan the validation scenarios of the spec against the module
