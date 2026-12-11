## Context

Sveltos controllers on a management cluster authenticate to a GKE cluster with a Google access token for the fleet service account, on the cluster's DNS endpoint. GKE first checks the IAM permission `container.clusters.connect` on the project, then Kubernetes RBAC authorizes the request, with the service account mapped to a User named after its email.

## Decisions

### Predefined `roles/container.clusterViewer` for the connect permission

The role grants `container.clusters.connect`, `container.clusters.get`, `container.clusters.list`, `resourcemanager.projects.get` and `resourcemanager.projects.list`. It grants no Kubernetes API access through IAM, so RBAC alone decides what the service account can do in the cluster.

Alternative: a project custom role with only `container.clusters.connect`. Rejected because each project would need the role created first, and some projects already carry such a role owned by another repository.

### `cluster-admin` through a ClusterRoleBinding

Sveltos installs and removes add-ons of any kind, CRDs included, so it needs `cluster-admin`, as with a kubeconfig registration. The subject keeps `namespace = ""`, which avoids a permanent plan difference on User subjects.

### Opt-in object variable

The variable follows the `kyverno_firewall_rule` pattern: an object with `enable`, disabled by default. The service account email has no default, so the module carries no organization-specific identity. A validation rejects an enabled object without a Google service account email.

### The caller's default kubernetes provider

The module takes no provider configuration. The ClusterRoleBinding uses the caller's default `kubernetes` provider, which in the GKE infrastructure repositories already points at the project's cluster.

### One instance per project

The module runs once per project, as its log exclusions and SSL policies already require: they have fixed names, so a second instance in the same project collides with the first. The project IAM grant therefore has a single owner and gives connect access to every cluster in the project. In a project with several clusters, the extra clusters get their ClusterRoleBinding outside the module. A separate switch for the IAM grant was rejected: it would only help a project that runs the module more than once, which the module does not support.

## Risks

- Adding the `kubernetes` provider requirement makes `terraform init` resolve that provider in every caller. Callers that already use `hashicorp/kubernetes` keep their locked version when it satisfies `>= 2.7`.
- Enabling the feature without a default kubernetes provider fails at apply time, when the binding is created.
- `roles/container.clusterViewer` is a project grant, so the fleet account can connect to every cluster in the project, not only the bound one. Without a ClusterRoleBinding it has no Kubernetes permissions there.
