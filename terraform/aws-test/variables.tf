# =============================================================================
# AWS test environment for the smp-ansible install runbook (INSTALL-ORDER.md)
# =============================================================================
# Stands up Rocky Linux 9 EC2 instances matching the basic/advanced topology so
# you can follow the install runbook by hand. ONLINE path (GHCR) — no airgap.
# Outputs a server_ips.json env block that feeds scripts/inject-inventory.sh.
# =============================================================================

variable "region" {
  description = "AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "env_name" {
  description = "Environment name → inventory/<env>/ and hostname prefix (lowercase)"
  type        = string
  default     = "awstest"
  validation {
    condition     = can(regex("^[a-z0-9]+$", var.env_name))
    error_message = "env_name must be lowercase alphanumeric (used in hostnames)."
  }
}

variable "deployment_mode" {
  description = "basic (single instances, 1 master) or advanced (HA clusters, 3 masters)"
  type        = string
  default     = "basic"
  validation {
    condition     = contains(["basic", "advanced"], var.deployment_mode)
    error_message = "deployment_mode must be 'basic' or 'advanced'."
  }
}

variable "operator_cidr" {
  description = "Your public IP in CIDR form (e.g. 1.2.3.4/32) — SSH/k8s-API/HTTP ingress is restricted to this. REQUIRED."
  type        = string
  # No default: must be set. Find yours: curl -s https://checkip.amazonaws.com
}

variable "ssh_public_key" {
  description = "SSH public key material (contents of e.g. ~/.ssh/awstest-thor.pub) for the rocky user fallback."
  type        = string
}

variable "root_password" {
  description = "Root password set via cloud-init so vm-bootstrap.yml can SSH as root initially. NO DEFAULT — set via TF_VAR_root_password env or terraform.tfvars (do not commit a real value). secret-cleanup 2026-07-07: eski plaintext default kaldırıldı (prod root parolasıyla aynıydı)."
  type        = string
  sensitive   = true
}

variable "use_spot" {
  description = "Use spot instances (cheapest). Set false for on-demand if spot interruptions disrupt your test."
  type        = bool
  default     = true
}

# --- Instance sizing (spot-friendly, RKE2-capable) ---
variable "k8s_master_type" {
  type    = string
  default = "t3.large" # 2 vCPU / 8 GB — RKE2 control plane
}
variable "k8s_worker_type" {
  type    = string
  default = "t3.large" # 2 vCPU / 8 GB — RKE2 + Longhorn
}
variable "data_type" {
  type    = string
  default = "t3.medium" # 2 vCPU / 4 GB — single data services for a test
}
variable "apigw_type" {
  type    = string
  default = "t3.small"
}

variable "k8s_root_gb" {
  type    = number
  default = 60 # containerd + Longhorn need room
}
variable "data_root_gb" {
  type    = number
  default = 40
}

variable "worker_count_basic" {
  type    = number
  default = 2 # basic test: 1 master + 2 workers (docs say 3; 2 keeps it lean)
}
variable "worker_count_advanced" {
  type    = number
  default = 3
}

# Optional services in BASIC mode (advanced always provisions the full set).
variable "basic_enable_seaweedfs" {
  type    = bool
  default = false
}
variable "basic_enable_etcd" {
  type    = bool
  default = false # basic PG is single (no Patroni) → no dedicated etcd
}

# --- Rocky Linux 9 AMI lookup ---
variable "rocky_ami_owner" {
  description = "Owner account for the official Rocky Linux 9 AMIs"
  type        = string
  default     = "792107900819"
}
variable "rocky_ami_name" {
  description = "Name filter for the Rocky 9 AMI (most_recent match)"
  type        = string
  default     = "Rocky-9-EC2-Base-*"
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
variable "subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}
