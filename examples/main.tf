terraform {
  required_version = ">= 1.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 4.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.7"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

data "google_client_config" "default" {}

# The module creates the Sveltos fleet ClusterRoleBinding through this provider.
provider "kubernetes" {
  host                   = "https://${module.gke.endpoint}"
  token                  = data.google_client_config.default.access_token
  cluster_ca_certificate = base64decode(module.gke.ca_certificate)
}

module "gke" {
  source                     = "terraform-google-modules/kubernetes-engine/google"
  project_id                 = var.project_id
  name                       = "gke-test-1"
  region                     = "us-central1"
  zones                      = ["us-central1-a", "us-central1-b", "us-central1-f"]
  network                    = "vpc-01"
  subnetwork                 = "us-central1-01"
  ip_range_pods              = "us-central1-01-gke-01-pods"
  ip_range_services          = "us-central1-01-gke-01-services"
  http_load_balancing        = false
  network_policy             = false
  horizontal_pod_autoscaling = true
  filestore_csi_driver       = false
  dns_cache                  = false

  node_pools = [
    {
      name                       = "default-node-pool"
      machine_type               = "e2-medium"
      node_locations             = "us-central1-b,us-central1-c"
      min_count                  = 1
      max_count                  = 100
      local_ssd_count            = 0
      spot                       = false
      disk_size_gb               = 100
      disk_type                  = "pd-standard"
      image_type                 = "COS_CONTAINERD"
      enable_gcfs                = false
      enable_gvnic               = false
      logging_variant            = "DEFAULT"
      auto_repair                = true
      auto_upgrade               = true
      service_account            = "project-service-account@${var.project_id}.iam.gserviceaccount.com"
      preemptible                = false
      initial_node_count         = 80
      accelerator_count          = 1
      accelerator_type           = "nvidia-l4"
      gpu_driver_version         = "LATEST"
      gpu_sharing_strategy       = "TIME_SHARING"
      max_shared_clients_per_gpu = 2
    },
  ]

  node_pools_oauth_scopes = {
    all = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]
  }

  node_pools_labels = {
    all = {}

    default-node-pool = {
      default-node-pool = true
    }
  }

  node_pools_metadata = {
    all = {}

    default-node-pool = {
      node-pool-metadata-custom-value = "my-node-pool"
    }
  }

  node_pools_taints = {
    all = []

    default-node-pool = [
      {
        key    = "default-node-pool"
        value  = true
        effect = "PREFER_NO_SCHEDULE"
      },
    ]
  }

  node_pools_tags = {
    all = []

    default-node-pool = [
      "default-node-pool",
    ]
  }
}

module "vpc" {
  source  = "terraform-google-modules/network/google"
  version = "~> 12.0"

  project_id   = var.project_id
  network_name = "example-vpc"
  routing_mode = "GLOBAL"

  subnets = [
    {
      subnet_name   = "subnet-01"
      subnet_ip     = "10.10.10.0/24"
      subnet_region = "us-west1"
    },
    {
      subnet_name           = "subnet-02"
      subnet_ip             = "10.10.20.0/24"
      subnet_region         = "us-west1"
      subnet_private_access = "true"
      subnet_flow_logs      = "true"
      description           = "This subnet has a description"
    },
    {
      subnet_name               = "subnet-03"
      subnet_ip                 = "10.10.30.0/24"
      subnet_region             = "us-west1"
      subnet_flow_logs          = "true"
      subnet_flow_logs_interval = "INTERVAL_10_MIN"
      subnet_flow_logs_sampling = 0.7
      subnet_flow_logs_metadata = "INCLUDE_ALL_METADATA"
    }
  ]

  secondary_ranges = {
    subnet-01 = [
      {
        range_name    = "subnet-01-secondary-01"
        ip_cidr_range = "192.168.64.0/24"
      },
    ]

    subnet-02 = []
  }

  routes = [
    {
      name              = "egress-internet"
      description       = "route through IGW to access internet"
      destination_range = "0.0.0.0/0"
      tags              = "egress-inet"
      next_hop_internet = "true"
    },
    {
      name                   = "app-proxy"
      description            = "route through proxy to reach app"
      destination_range      = "10.50.10.0/24"
      tags                   = "app-proxy"
      next_hop_instance      = "app-proxy-instance"
      next_hop_instance_zone = "us-west1-a"
    },
  ]
}

module "infrastructure_elements" {
  source = ".."

  # core module inputs
  project_id = var.project_id

  # Kyverno firewall example: override as needed
  kyverno_firewall_rule = {
    enable        = true
    network       = module.vpc.network_self_link
    source_ranges = [module.gke.master_ipv4_cidr_block]
  }

  # Sveltos fleet access: let a Sveltos management cluster manage this cluster
  # through GCP Workload Identity.
  sveltos_fleet_access = {
    enable                = true
    service_account_email = "sveltos-fleet@your-sveltos-project.iam.gserviceaccount.com"
  }

  # Structured Kubernetes log exclusions.
  # Each entry generates a GCP log exclusion scoped to a namespace or GKE cluster.
  # The resource persists in state when enabled = false — toggle without destroy/recreate.
  k8s_log_exclusions = {
    # Silence Typesense Raft recovery noise in stage (actively enabled)
    "typesense-stage-log-filter" = {
      scope                  = "namespace"
      cluster_name           = "gke-test-1"
      namespace              = "typesense-clusters-stage"
      exclude_below_severity = "ERROR"
      enabled                = true
      description            = "Suppress Typesense INFO/WARNING logs in stage to prevent billing runaway"
    }
    # Production filter created but disabled — activate during incidents
    "typesense-prod-log-filter" = {
      scope                  = "namespace"
      cluster_name           = "gke-prod-1"
      namespace              = "typesense-clusters-main"
      exclude_below_severity = "ERROR"
      enabled                = false
      description            = "Suppress Typesense INFO/WARNING logs in production (disabled by default)"
    }
    # Example: cluster-scoped exclusion for a dedicated dev cluster
    "dev-cluster-log-filter" = {
      scope                  = "cluster"
      cluster_name           = "dev-cluster"
      exclude_below_severity = "WARNING"
      enabled                = false
      description            = "Silence DEBUG/INFO logs for all workloads on the dev cluster (disabled by default)"
    }
    # Example: namespace + container_name selector — target a specific container
    "typesense-stage-container-filter" = {
      scope                  = "namespace"
      cluster_name           = "gke-test-1"
      namespace              = "typesense-clusters-stage"
      container_name         = "typesense"
      exclude_below_severity = "ERROR"
      enabled                = true
      description            = "Suppress INFO/WARNING logs from the typesense container only in stage"
    }
    # Example: namespace + pod label selector — target pods by Kubernetes label
    "typesense-stage-pod-label-filter" = {
      scope                  = "namespace"
      cluster_name           = "gke-test-1"
      namespace              = "typesense-clusters-stage"
      pod_label_key          = "app.kubernetes.io/name"
      pod_label_value        = "typesense"
      exclude_below_severity = "ERROR"
      enabled                = true
      description            = "Suppress INFO/WARNING logs from pods labelled app.kubernetes.io/name=typesense in stage"
    }
  }

  # Custom log exclusions with arbitrary GCP filter strings.
  # Add enabled = false to deactivate without destroying the resource.
  custom_exclusions = {
    "my-app-debug-exclusion" = {
      filter      = "resource.type=\"k8s_container\" AND resource.labels.namespace_name=\"my-app\" AND severity<\"WARNING\""
      description = "Suppress debug logs from my-app namespace"
      enabled     = true
    }
  }
}
