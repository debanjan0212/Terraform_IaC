# Core Infrastructure Helm Charts

# 0. ESign Platform (StorageClasses, Namespaces, PVs, PVCs, Karpenter Config)
resource "helm_release" "esign_platform" {
  name      = "esign-platform"
  chart     = "${path.module}/../../helm/charts/esign-platform"
  namespace = "default"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = concat(
    [yamlencode({
      # Storage Classes
      storageclasses = {
        gp3 = {
          provisioner = "ebs.csi.aws.com"
          parameters = {
            type      = "gp3"
            encrypted = "true"
          }
          volumeBindingMode    = "WaitForFirstConsumer"
          allowVolumeExpansion = true
        }
        gp3_encrypted = {
          nameOverride = "gp3-encrypted"
          provisioner  = "ebs.csi.aws.com"
          parameters = {
            type      = "gp3"
            encrypted = "true"
          }
          volumeBindingMode    = "WaitForFirstConsumer"
          allowVolumeExpansion = true
        }
        efs = {
          provisioner       = "efs.csi.aws.com"
          volumeBindingMode = "Immediate"
        }
      }

      # Namespaces - managed by 08-namespaces.tf, not by this chart
      # namespaces = []

      # Persistent Volumes (bind to pre-created EBS/EFS)
      persistentvolumes = {
        jenkins = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.jenkins.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.jenkins.id
          }
          claimRef = {
            name      = "jenkins"
            namespace = "platform-tools"
          }
          nodeAffinity = {
            zones = ["ap-southeast-1a"]
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        prometheus = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.prometheus.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.prometheus.id
          }
          claimRef = {
            name      = "prometheus"
            namespace = "monitoring"
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        grafana = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.grafana.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.grafana.id
          }
          claimRef = {
            name      = "grafana"
            namespace = "monitoring"
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        alertmanager = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.alertmanager.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.alertmanager.id
          }
          claimRef = {
            name      = "alertmanager"
            namespace = "monitoring"
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        loki = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.loki.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.loki.id
          }
          claimRef = {
            name      = "loki"
            namespace = "monitoring"
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        kong_postgresql = {
          accessMode = "ReadWriteOnce"
          size       = "${aws_ebs_volume.kong_postgresql.size}Gi"
          csi = {
            driver       = "ebs.csi.aws.com"
            volumeHandle = aws_ebs_volume.kong_postgresql.id
          }
          claimRef = {
            name      = "kong-postgresql"
            namespace = "kong"
          }
          storageClassName              = "gp3"
          persistentVolumeReclaimPolicy = "Retain"
        }
        shared_efs = {
          nameOverride = "shared-efs"
          accessMode   = "ReadWriteMany"
          size         = "10Gi"
          csi = {
            driver       = "efs.csi.aws.com"
            volumeHandle = aws_efs_file_system.shared.id
          }
          claimRef = {
            name      = "shared-efs"
            namespace = "dev"
          }
          storageClassName              = "efs"
          persistentVolumeReclaimPolicy = "Retain"
        }
      }

      # Cert-Manager ClusterIssuers
      cert_manager = {
        clusterissuers = {
          letsencrypt_prod = {
            email = "admin@esign.local"
            solvers = [{
              dns01 = {
                route53 = {}
              }
            }]
          }
        }
      }

      # External Secrets ClusterSecretStores
      external_secrets_operator = {
        clustersecretstores = {
          default = {
            provider = {
              aws = {
                service = "SecretsManager"
                region  = var.aws_region
                auth = {
                  jwt = {
                    serviceAccountRef = {
                      name      = "external-secrets"
                      namespace = "kube-system"
                    }
                  }
                }
              }
            }
          }
        }
      }
    })],
    # Karpenter objects need the Karpenter CRDs, so render them only when Karpenter is installed
    var.enable_karpenter ? [yamlencode({
      karpenter = {
        ec2nodeclasses = {
          default = {
            spec = {
              role = "KarpenterNodeRole-${local.cluster_name}"
              amiSelectorTerms = [{
                alias = "al2023@latest"
              }]
              subnetSelectorTerms = [{
                tags = {
                  "karpenter.sh/discovery" = local.cluster_name
                }
              }]
              securityGroupSelectorTerms = [{
                tags = {
                  "karpenter.sh/discovery" = local.cluster_name
                }
              }]
              tags = {
                "karpenter.sh/discovery" = local.cluster_name
              }
            }
          }
        }
        nodepools = {
          default = {
            template = {
              spec = {
                nodeClassRef = {
                  group = "karpenter.k8s.aws"
                  kind  = "EC2NodeClass"
                  name  = "default"
                }
                requirements = [
                  {
                    key      = "kubernetes.io/arch"
                    operator = "In"
                    values   = ["amd64"]
                  },
                  {
                    key      = "kubernetes.io/os"
                    operator = "In"
                    values   = ["linux"]
                  },
                  {
                    key      = "karpenter.sh/capacity-type"
                    operator = "In"
                    values   = ["on-demand"]
                  },
                  {
                    key      = "karpenter.k8s.aws/instance-category"
                    operator = "In"
                    values   = ["c", "m", "r"]
                  },
                  {
                    key      = "karpenter.k8s.aws/instance-cpu"
                    operator = "In"
                    values   = ["4", "8", "16"]
                  },
                  {
                    key      = "karpenter.k8s.aws/instance-generation"
                    operator = "Gt"
                    values   = ["2"]
                  }
                ]
              }
            }
            limits = {
              cpu = 100
            }
            disruption = {
              consolidationPolicy = "WhenEmptyOrUnderutilized"
              consolidateAfter    = "30s"
            }
          }
        }
      }
    })] : []
  )

  depends_on = [
    module.eks.eks_managed_node_groups,
    helm_release.aws_ebs_csi_driver,
    helm_release.aws_efs_csi_driver,
    helm_release.cert_manager,
    helm_release.external_secrets,
    helm_release.karpenter
  ]
}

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

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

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

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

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

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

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

  depends_on = [
    module.eks.eks_managed_node_groups,
    helm_release.aws_load_balancer_controller
  ]
}

# 8. Ingress NGINX (Internal)
resource "helm_release" "ingress_nginx" {
  count = var.enable_ingress_nginx ? 1 : 0

  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = "4.11.3"
  namespace  = "default"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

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

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      fullnameOverride = "kong"
      # Main Kong deployment tolerations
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
        image = {
          registry   = "docker.io"
          repository = "library/postgres"
          tag        = "16"
        }
        primary = {
          persistence = {
            storageClass = "gp3"
            size         = "8Gi"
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
    helm_release.aws_load_balancer_controller,
    helm_release.esign_platform
  ]
}
