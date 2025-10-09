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
