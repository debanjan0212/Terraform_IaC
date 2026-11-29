# IAM IRSA Roles for service accounts

# 1. EBS CSI Driver IRSA Role
module "ebs_csi_irsa_role" {
  count = var.enable_aws_ebs_csi_driver ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name             = "${local.cluster_name}-ebs-csi-driver"
  attach_ebs_csi_policy = true

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }

  tags = local.common_tags
}

# 2. EFS CSI Driver IRSA Role
module "efs_csi_irsa_role" {
  count = var.enable_aws_efs_csi_driver ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name             = "${local.cluster_name}-efs-csi-driver"
  attach_efs_csi_policy = true

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:efs-csi-controller-sa"]
    }
  }

  tags = local.common_tags
}

# 3. AWS Load Balancer Controller IRSA Role
module "aws_load_balancer_controller_irsa_role" {
  count = var.enable_aws_load_balancer_controller ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name                              = "${local.cluster_name}-aws-load-balancer-controller"
  attach_load_balancer_controller_policy = true

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:aws-load-balancer-controller"]
    }
  }

  tags = local.common_tags
}

# 4. External Secrets Operator IRSA Role
module "external_secrets_irsa_role" {
  count = var.enable_external_secrets ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name = "${local.cluster_name}-external-secrets"

  # Custom policy for Secrets Manager access
  role_policy_arns = {
    secrets_manager = aws_iam_policy.external_secrets_policy[0].arn
  }

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:external-secrets"]
    }
  }

  tags = local.common_tags
}

# External Secrets IAM Policy
resource "aws_iam_policy" "external_secrets_policy" {
  count = var.enable_external_secrets ? 1 : 0

  name        = "${local.cluster_name}-external-secrets-policy"
  description = "Policy for External Secrets Operator to access Secrets Manager"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
        "secretsmanager:DescribeSecret",
        "secretsmanager:ListSecretVersionIds"
      ]
      Resource = "arn:aws:secretsmanager:${var.aws_region}:*:secret:dev/*"
    }]
  })

  tags = local.common_tags
}

# 5. Cert Manager IRSA Role
module "cert_manager_irsa_role" {
  count = var.enable_cert_manager ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name = "${local.cluster_name}-cert-manager"

  # Custom policy for Route53 access
  role_policy_arns = {
    route53 = aws_iam_policy.cert_manager_policy[0].arn
  }

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:cert-manager"]
    }
  }

  tags = local.common_tags
}

# Cert Manager IAM Policy
resource "aws_iam_policy" "cert_manager_policy" {
  count = var.enable_cert_manager ? 1 : 0

  name        = "${local.cluster_name}-cert-manager-policy"
  description = "Policy for Cert Manager to access Route53"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:GetChange", "route53:ListHostedZones", "route53:ListHostedZonesByName"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets"]
        Resource = [for id in var.hosted_zone_ids : "arn:aws:route53:::hostedzone/${id}"]
      }
    ]
  })

  tags = local.common_tags

  lifecycle {
    precondition {
      condition     = length(var.hosted_zone_ids) > 0
      error_message = "Set hosted_zone_ids to the Route 53 zones cert-manager may change, or set enable_cert_manager = false."
    }
  }
}

# 6. Karpenter Controller IRSA Role
module "karpenter_irsa_role" {
  count = var.enable_karpenter ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name                          = "${local.cluster_name}-karpenter-controller"
  attach_karpenter_controller_policy = true
  cluster_autoscaler_cluster_names   = [local.cluster_name]

  # Node IAM role ARNs for Karpenter
  karpenter_controller_node_iam_role_arns = [
    module.eks.eks_managed_node_groups["platform"].iam_role_arn,
    module.eks.eks_managed_node_groups["application"].iam_role_arn
  ]

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:karpenter"]
    }
  }

  tags = local.common_tags
}

# 7. Loki IRSA Role (S3 Access for Log Storage)
resource "aws_iam_policy" "loki_s3" {
  count = var.enable_loki ? 1 : 0

  name        = "${local.cluster_name}-loki-s3"
  description = "IAM policy for Loki to access S3 bucket for log storage"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = aws_s3_bucket.loki.arn
      },
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject"
        ]
        Resource = "${aws_s3_bucket.loki.arn}/*"
      }
    ]
  })

  tags = local.common_tags
}

module "loki_irsa_role" {
  count = var.enable_loki ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name = "${local.cluster_name}-loki"

  role_policy_arns = {
    loki_s3 = aws_iam_policy.loki_s3[0].arn
  }

  oidc_providers = {
    ex = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["monitoring:loki"]
    }
  }

  tags = local.common_tags
}
