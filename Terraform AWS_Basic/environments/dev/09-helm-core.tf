# Core Infrastructure Helm Charts

# 1. AWS EBS CSI Driver
resource "helm_release" "aws_ebs_csi_driver" {
  count = var.enable_aws_ebs_csi_driver ? 1 : 0

  name       = "aws-ebs-csi-driver"
  repository = "https://kubernetes-sigs.github.io/aws-ebs-csi-driver"
  chart      = "aws-ebs-csi-driver"
  version    = "2.37.0"
  namespace  = "kube-system"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      controller = {
        serviceAccount = {
          annotations = {
            "eks.amazonaws.com/role-arn" = module.ebs_csi_irsa_role[0].iam_role_arn
          }
        }
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
    })
  ]

  depends_on = [
    module.eks.eks_managed_node_groups
  ]
}

# 2. AWS EFS CSI Driver
resource "helm_release" "aws_efs_csi_driver" {
  count = var.enable_aws_efs_csi_driver ? 1 : 0

  name       = "aws-efs-csi-driver"
  repository = "https://kubernetes-sigs.github.io/aws-efs-csi-driver"
  chart      = "aws-efs-csi-driver"
  version    = "3.1.2"
  namespace  = "kube-system"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      controller = {
        serviceAccount = {
          annotations = {
            "eks.amazonaws.com/role-arn" = module.efs_csi_irsa_role[0].iam_role_arn
          }
        }
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 3. AWS Load Balancer Controller
resource "helm_release" "aws_load_balancer_controller" {
  count = var.enable_aws_load_balancer_controller ? 1 : 0

  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "1.10.1"
  namespace  = "kube-system"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      clusterName = local.cluster_name
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.aws_load_balancer_controller_irsa_role[0].iam_role_arn
        }
      }
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 4. Cert Manager
resource "helm_release" "cert_manager" {
  count = var.enable_cert_manager ? 1 : 0

  name       = "cert-manager"
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  version    = "v1.16.2"
  namespace  = "kube-system"

  values = [
    yamlencode({
      crds = {
        enabled = true
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.cert_manager_irsa_role[0].iam_role_arn
        }
      }
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
      webhook = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
      cainjector = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
      startupapicheck = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 5. External Secrets Operator
resource "helm_release" "external_secrets" {
  count = var.enable_external_secrets ? 1 : 0

  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = "0.11.0"
  namespace  = "kube-system"

  values = [
    yamlencode({
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.external_secrets_irsa_role[0].iam_role_arn
        }
      }
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
      webhook = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
      certController = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 6. Metrics Server
resource "helm_release" "metrics_server" {
  count = var.enable_metrics_server ? 1 : 0

  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.12.2"
  namespace  = "kube-system"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 7. Karpenter
resource "helm_release" "karpenter" {
  count = var.enable_karpenter ? 1 : 0

  name       = "karpenter"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = "1.7.1"
  namespace  = "kube-system"

  values = [
    yamlencode({
      settings = {
        clusterName       = local.cluster_name
        interruptionQueue = "${local.cluster_name}-karpenter"
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.karpenter_irsa_role[0].iam_role_arn
        }
      }
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
      resources = {
        requests = {
          cpu    = "1"
          memory = "1Gi"
        }
        limits = {
          cpu    = "1"
          memory = "1Gi"
        }
      }
    })
  ]

  depends_on = [module.eks.eks_managed_node_groups]
}

# 8. Ingress NGINX (Internal)
resource "helm_release" "ingress_nginx" {
  count = var.enable_ingress_nginx ? 1 : 0

  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = "4.11.3"
  namespace  = "default"

  values = [
    yamlencode({
      controller = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
        service = {
          type = "LoadBalancer"
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type"            = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internal"
            "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
            "service.beta.kubernetes.io/aws-load-balancer-name"            = "nginx-internal-lb"
          }
        }
        admissionWebhooks = {
          patch = {
            nodeSelector = {
              nodegroup = "platform"
            }
            tolerations = [{
              key      = "platform"
              operator = "Equal"
              value    = "true"
              effect   = "NoSchedule"
            }]
          }
        }
      }
    })
  ]

  depends_on = [helm_release.aws_load_balancer_controller]
}

# 9. Kong API Gateway (External)
resource "random_password" "kong_postgresql" {
  count = var.enable_kong ? 1 : 0

  length  = 24
  special = false # Helm --set parsing splits on commas and treats backslashes as escapes
}

resource "helm_release" "kong" {
  count = var.enable_kong ? 1 : 0

  name       = "kong"
  repository = "https://charts.konghq.com"
  chart      = "kong"
  version    = "2.41.1"
  namespace  = "kong"

  values = [
    yamlencode({
      fullnameOverride = "kong"
      nodeSelector = {
        nodegroup = "platform"
      }
      tolerations = [{
        key      = "platform"
        operator = "Equal"
        value    = "true"
        effect   = "NoSchedule"
      }]
      ingressController = {
        enabled = true
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }]
      }
      proxy = {
        type = "LoadBalancer"
        service = {
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type"            = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internet-facing"
            "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
            "service.beta.kubernetes.io/aws-load-balancer-name"            = "kong-proxy-lb"
          }
        }
      }
      postgresql = {
        enabled = true
        auth = {
          database = "kong"
        }
        primary = {
          nodeSelector = {
            nodegroup = "platform"
          }
          tolerations = [{
            key      = "platform"
            operator = "Equal"
            value    = "true"
            effect   = "NoSchedule"
          }]
        }
      }
    })
  ]

  set_sensitive {
    name  = "postgresql.auth.password"
    value = random_password.kong_postgresql[0].result
    type  = "string"
  }

  depends_on = [
    kubernetes_namespace.kong,
    helm_release.aws_load_balancer_controller
  ]
}
