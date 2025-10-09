# EKS Cluster Module
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.31"

  cluster_name    = local.cluster_name
  cluster_version = var.cluster_version

  # Network configuration
  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnets
  control_plane_subnet_ids = module.vpc.private_subnets

  # Cluster endpoint access
  cluster_endpoint_private_access = true
  cluster_endpoint_public_access  = true

  # Enable IRSA
  enable_irsa = true

  # Cluster creator admin permissions
  enable_cluster_creator_admin_permissions = true

  # EKS Add-ons - Configure within EKS module for proper ordering
  cluster_addons = {
    # Core addons that need to be created BEFORE compute
    vpc-cni = {
      most_recent = false
      addon_version = "v1.18.5-eksbuild.1"
      configuration_values = jsonencode({
        env = {
          ENABLE_PREFIX_DELEGATION = "true"
          ENABLE_POD_ENI           = "true"
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
    
    kube-proxy = {
      most_recent = true
      # addon_version = "v1.33.0-eksbuild.3"  # Use most recent instead
    }
    
    eks-pod-identity-agent = {
      most_recent = false
      addon_version = "v1.3.4-eksbuild.1"
    }
    
    # CoreDNS - Critical for node startup and pod networking
    coredns = {
      most_recent = false
      addon_version = "v1.11.3-eksbuild.1"
      configuration_values = jsonencode({
        replicaCount = 2
        resources = {
          limits = {
            memory = "170Mi"
          }
          requests = {
            cpu    = "100m"
            memory = "70Mi"
          }
        }
        # Add tolerations to schedule on platform nodes
        tolerations = [{
          key = "platform"
          operator = "Equal"
          value = "true"
          effect = "NoSchedule"
        }]
        nodeSelector = {
          nodegroup = "platform"
        }
      })
    }
    
    # EBS CSI Driver - Managed by Helm chart instead of EKS addon
    # aws-ebs-csi-driver = {
    #   most_recent = false
    #   addon_version = "v1.37.0-eksbuild.1"
    #   service_account_role_arn = module.ebs_csi_irsa_role[0].iam_role_arn
    #   configuration_values = jsonencode({
    #     controller = {
    #       tolerations = [{
    #         key = "platform"
    #         operator = "Equal"
    #         value = "true"
    #         effect = "NoSchedule"
    #       }]
    #       nodeSelector = {
    #         nodegroup = "platform"
    #       }
    #     }
    #   })
    # }
  }

  # Admin access entry - Remove if already exists
  # access_entries = {
  #   admin = {
  #     principal_arn = var.cluster_admin_arns[0]
  #     type          = "STANDARD"
  #     policy_associations = {
  #       admin = {
  #         policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  #         access_scope = {
  #           type = "cluster"
  #         }
  #       }
  #     }
  #   }
  # }

  # Platform node group for system services (Jenkins, ArgoCD, etc.)
  eks_managed_node_groups = {
    platform = {
      name            = "platform"
      use_name_prefix = false

      instance_types = ["m5.xlarge"]
      capacity_type  = "ON_DEMAND"

      min_size     = 3
      max_size     = 7
      desired_size = 3

      # Disk configuration
      block_device_mappings = {
        xvda = {
          device_name = "/dev/xvda"
          ebs = {
            volume_size           = 50
            volume_type           = "gp3"
            iops                  = 1000
            throughput            = 125
            encrypted             = true
            delete_on_termination = true
          }
        }
      }

      # Labels for platform services
      labels = {
        "nodegroup" = "platform"
        "purpose"   = "platform-services"
      }

      # Taints to prevent application pods from scheduling here
      taints = {
        platform = {
          key    = "platform"
          value  = "true"
          effect = "NO_SCHEDULE"
        }
      }

      update_config = {
        max_unavailable_percentage = 25
      }

      metadata_options = {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 2
        instance_metadata_tags      = "disabled"
      }

      tags = {
        NodeGroup = "platform"
      }
    }

    # Application node group for your applications
    application = {
      name            = "application"
      use_name_prefix = false

      instance_types = ["m5.xlarge"]
      capacity_type  = "ON_DEMAND"

      min_size     = 10
      max_size     = 20
      desired_size = 10

      # Disk configuration
      block_device_mappings = {
        xvda = {
          device_name = "/dev/xvda"
          ebs = {
            volume_size           = 50
            volume_type           = "gp3"
            iops                  = 1000
            throughput            = 125
            encrypted             = true
            delete_on_termination = true
          }
        }
      }

      # Labels for application workloads
      labels = {
        "nodegroup" = "application"
        "purpose"   = "application-workloads"
      }

      # Taints to prevent platform pods from scheduling here
      taints = {
        application = {
          key    = "application"
          value  = "true"
          effect = "NO_SCHEDULE"
        }
      }

      update_config = {
        max_unavailable_percentage = 25
      }

      metadata_options = {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 2
        instance_metadata_tags      = "disabled"
      }

      tags = {
        NodeGroup = "application"
      }
    }
  }

  tags = local.common_tags
}
