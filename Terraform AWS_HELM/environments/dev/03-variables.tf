# AWS Configuration
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "ap-southeast-1"
  
  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]{1}$", var.aws_region))
    error_message = "AWS region must be in the format: us-east-1, ap-southeast-1, etc."
  }
}

# VPC Configuration
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "172.20.0.0/16"
  
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "VPC CIDR must be a valid IPv4 CIDR block."
  }
}

variable "availability_zones" {
  description = "Availability zones"
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"]
}

# EKS Configuration
variable "cluster_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.33"
  
  validation {
    condition     = can(regex("^1\\.(2[89]|3[0-3])$", var.cluster_version))
    error_message = "Cluster version must be between 1.28 and 1.33."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public EKS API endpoint. No default on purpose: include the address you run Terraform from. An empty list turns the public endpoint off (private access only)."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.cluster_endpoint_public_access_cidrs : can(cidrhost(c, 0))])
    error_message = "Each entry must be a valid CIDR block, such as 203.0.113.10/32."
  }
}

# cert-manager DNS-01 scope
variable "hosted_zone_ids" {
  description = "Route 53 hosted zone IDs (such as Z0123456789ABCDEFGHIJ) that cert-manager may change records in. Required when enable_cert_manager is true."
  type        = list(string)
  default     = []
}

# Feature toggles for Helm charts
variable "enable_aws_ebs_csi_driver" {
  description = "Enable AWS EBS CSI Driver"
  type        = bool
  default     = true
}

variable "enable_aws_efs_csi_driver" {
  description = "Enable AWS EFS CSI Driver"
  type        = bool
  default     = true
}

variable "enable_aws_load_balancer_controller" {
  description = "Enable AWS Load Balancer Controller"
  type        = bool
  default     = true
}

variable "enable_cert_manager" {
  description = "Enable Cert Manager"
  type        = bool
  default     = true
}

variable "enable_external_secrets" {
  description = "Enable External Secrets Operator"
  type        = bool
  default     = true
}

variable "enable_metrics_server" {
  description = "Enable Metrics Server"
  type        = bool
  default     = true
}

variable "enable_karpenter" {
  description = "Enable Karpenter. Off by default: this code does not create the SQS interruption queue, the node IAM role and its access entry, or the security group discovery tag Karpenter needs. See the README."
  type        = bool
  default     = false
}

variable "enable_ingress_nginx" {
  description = "Enable Ingress NGINX"
  type        = bool
  default     = true
}

variable "enable_kong" {
  description = "Enable Kong API Gateway"
  type        = bool
  default     = true
}

# Monitoring & Logging
variable "enable_monitoring_stack" {
  description = "Enable monitoring stack (Prometheus, Grafana, Alertmanager)"
  type        = bool
  default     = true
}

variable "enable_loki" {
  description = "Enable Loki log aggregation"
  type        = bool
  default     = true
}

# CI/CD
variable "enable_jenkins" {
  description = "Enable Jenkins CI/CD server"
  type        = bool
  default     = true
}

variable "enable_argocd" {
  description = "Enable ArgoCD GitOps"
  type        = bool
  default     = true
}

variable "enable_argocd_apps" {
  description = "Enable ArgoCD Apps for auto-deployment"
  type        = bool
  default     = false
}
