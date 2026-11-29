# VPC Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnets" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

# EKS Cluster Outputs
output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64 encoded certificate data required to communicate with the cluster"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.aws_region}"
}

# Namespace Outputs
output "namespaces_created" {
  description = "List of created namespaces"
  value = [
    kubernetes_namespace.dev.metadata[0].name,
    kubernetes_namespace.kong.metadata[0].name,
    kubernetes_namespace.monitoring.metadata[0].name,
    kubernetes_namespace.platform_tools.metadata[0].name
  ]
}

# IRSA Role Outputs
output "ebs_csi_irsa_role_arn" {
  description = "EBS CSI Driver IRSA role ARN"
  value       = var.enable_aws_ebs_csi_driver ? module.ebs_csi_irsa_role[0].iam_role_arn : null
}

output "efs_csi_irsa_role_arn" {
  description = "EFS CSI Driver IRSA role ARN"
  value       = var.enable_aws_efs_csi_driver ? module.efs_csi_irsa_role[0].iam_role_arn : null
}

output "aws_load_balancer_controller_irsa_role_arn" {
  description = "AWS Load Balancer Controller IRSA role ARN"
  value       = var.enable_aws_load_balancer_controller ? module.aws_load_balancer_controller_irsa_role[0].iam_role_arn : null
}

output "karpenter_irsa_role_arn" {
  description = "Karpenter IRSA role ARN"
  value       = var.enable_karpenter ? module.karpenter_irsa_role[0].iam_role_arn : null
}

output "loki_irsa_role_arn" {
  description = "Loki IRSA role ARN"
  value       = var.enable_loki ? module.loki_irsa_role[0].iam_role_arn : null
}

# Storage Outputs
output "ebs_volumes" {
  description = "EBS volume IDs and sizes"
  value = {
    jenkins = {
      id   = aws_ebs_volume.jenkins.id
      size = aws_ebs_volume.jenkins.size
    }
    prometheus = {
      id   = aws_ebs_volume.prometheus.id
      size = aws_ebs_volume.prometheus.size
    }
    grafana = {
      id   = aws_ebs_volume.grafana.id
      size = aws_ebs_volume.grafana.size
    }
    alertmanager = {
      id   = aws_ebs_volume.alertmanager.id
      size = aws_ebs_volume.alertmanager.size
    }
    loki = {
      id   = aws_ebs_volume.loki.id
      size = aws_ebs_volume.loki.size
    }
    kong_postgresql = {
      id   = aws_ebs_volume.kong_postgresql.id
      size = aws_ebs_volume.kong_postgresql.size
    }
  }
}

output "efs_filesystem" {
  description = "EFS filesystem information"
  value = {
    id       = aws_efs_file_system.shared.id
    dns_name = aws_efs_file_system.shared.dns_name
  }
}

output "loki_s3_bucket" {
  description = "S3 bucket for Loki logs"
  value       = aws_s3_bucket.loki.id
}

# Service Endpoints (LoadBalancers will be created by Helm releases)
output "service_endpoints_info" {
  description = "Information about service endpoints (check after deployment)"
  value = {
    grafana       = "Run: kubectl get svc -n monitoring kube-prometheus-stack-grafana -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
    argocd        = "Run: kubectl get svc -n platform-tools argocd-server -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
    jenkins       = "Run: kubectl get svc -n platform-tools jenkins -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
    kong_proxy    = "Run: kubectl get svc -n kong kong-proxy -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
    nginx_ingress = "Run: kubectl get svc -n default ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
  }
}
