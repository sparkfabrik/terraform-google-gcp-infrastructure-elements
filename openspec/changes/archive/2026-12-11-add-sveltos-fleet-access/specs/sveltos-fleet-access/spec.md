## ADDED Requirements

### Requirement: Sveltos fleet access is opt-in
The module SHALL accept a `sveltos_fleet_access` variable of type `object({ enable = bool, service_account_email = optional(string), cluster_role_binding_name = optional(string, "sveltos-fleet-cluster-admin") })` with default `{ enable = false }`. When `enable` is false, the module SHALL create no Sveltos fleet resource.

#### Scenario: Default creates nothing
- **WHEN** `sveltos_fleet_access` is omitted
- **THEN** the plan SHALL contain no `google_project_iam_member.sveltos_fleet_connect` and no `kubernetes_cluster_role_binding_v1.sveltos_fleet_cluster_admin`

---

### Requirement: Enabled access grants connect and cluster-admin
When `enable` is true, the module SHALL grant `serviceAccount:<service_account_email>` the role `roles/container.clusterViewer` on `project_id`, and SHALL create a ClusterRoleBinding named `cluster_role_binding_name` that binds the User `<service_account_email>` to the ClusterRole `cluster-admin`.

#### Scenario: Enabled with an email
- **WHEN** `sveltos_fleet_access = { enable = true, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com" }`
- **THEN** the plan SHALL contain one project IAM member with role `roles/container.clusterViewer` and member `serviceAccount:sveltos-fleet@example-project.iam.gserviceaccount.com`
- **AND** one ClusterRoleBinding `sveltos-fleet-cluster-admin` whose subject is the User `sveltos-fleet@example-project.iam.gserviceaccount.com`

#### Scenario: Custom binding name
- **WHEN** `cluster_role_binding_name = "fleet-admin"` and `enable = true`
- **THEN** the ClusterRoleBinding SHALL be named `fleet-admin`

---

### Requirement: Enabled access requires a service account email
The module SHALL reject a `sveltos_fleet_access` with `enable = true` whose `service_account_email` is null or does not end in `.iam.gserviceaccount.com`.

#### Scenario: Missing email
- **WHEN** `sveltos_fleet_access = { enable = true }`
- **THEN** validation SHALL fail with an error naming `service_account_email`

#### Scenario: Not a service account email
- **WHEN** `service_account_email = "someone@example.com"` and `enable = true`
- **THEN** validation SHALL fail

---

### Requirement: Invalid settings are rejected at plan time

The module SHALL reject `enable = null` and a `cluster_role_binding_name` that is not a valid Kubernetes object name.

#### Scenario: Null enable

- **WHEN** `sveltos_fleet_access = { enable = null, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com" }`
- **THEN** validation SHALL fail on `sveltos_fleet_access`

#### Scenario: Empty binding name

- **WHEN** `sveltos_fleet_access = { enable = true, service_account_email = "sveltos-fleet@example-project.iam.gserviceaccount.com", cluster_role_binding_name = "" }`
- **THEN** validation SHALL fail on `sveltos_fleet_access`

### Requirement: The binding name is exposed
The module SHALL output `sveltos_fleet_cluster_role_binding_name`: the ClusterRoleBinding name when enabled, null otherwise.

#### Scenario: Output when disabled
- **WHEN** `enable = false`
- **THEN** `sveltos_fleet_cluster_role_binding_name` SHALL be null
