# CI/CD Stack Helm Charts
# Jenkins and ArgoCD for CI/CD pipelines

# 1. Jenkins (CI/CD Server)
resource "random_password" "jenkins_admin" {
  count = var.enable_jenkins ? 1 : 0

  length  = 24
  special = false # Helm --set parsing splits on commas and treats backslashes as escapes
}

resource "helm_release" "jenkins" {
  count = var.enable_jenkins ? 1 : 0

  name       = "jenkins"
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = "5.7.15"
  namespace  = "platform-tools"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 900

  values = [
    yamlencode({
      controller = {
        
        serviceType = "LoadBalancer"
        serviceAnnotations = {
          "service.beta.kubernetes.io/aws-load-balancer-type"   = "nlb"
          "service.beta.kubernetes.io/aws-load-balancer-scheme" = "internal"
        }
        
        resources = {
          requests = {
            cpu    = "500m"
            memory = "1Gi"
          }
          limits = {
            cpu    = "2"
            memory = "4Gi"
          }
        }
        
        installPlugins = [
          "kubernetes:latest",
          "workflow-aggregator:latest",
          "git:latest",
          "configuration-as-code:latest",
          "blueocean:latest"
        ]
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      persistence = {
        enabled      = true
        storageClass = "gp3"
        accessMode   = "ReadWriteOnce"
        size         = "20Gi"
# volumeName   = "jenkins"  # Removed - StatefulSets use dynamic naming
      }
      
      agent = {
        resources = {
          requests = {
            cpu    = "250m"
            memory = "512Mi"
          }
          limits = {
            cpu    = "1"
            memory = "2Gi"
          }
        }
      }
    })
  ]

  set_sensitive {
    name  = "controller.admin.password"
    value = random_password.jenkins_admin[0].result
    type  = "string"
  }

  depends_on = [
    helm_release.esign_platform
  ]
}

# 2. ArgoCD (GitOps Continuous Delivery)
resource "helm_release" "argocd" {
  count = var.enable_argocd ? 1 : 0

  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "7.7.12"
  namespace  = "platform-tools"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      global = {
        domain = "argocd.${local.cluster_name}.local"
      }
      
      server = {
        service = {
          type = "LoadBalancer"
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type"   = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-scheme" = "internal"
          }
        }
        
        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "512Mi"
          }
        }
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      controller = {
        resources = {
          requests = {
            cpu    = "250m"
            memory = "512Mi"
          }
          limits = {
            cpu    = "1"
            memory = "1Gi"
          }
        }
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      repoServer = {
        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "512Mi"
          }
        }
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      applicationSet = {
        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "250m"
            memory = "256Mi"
          }
        }
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      redis = {
        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "250m"
            memory = "256Mi"
          }
        }
        
        nodeSelector = {
          nodegroup = "platform"
        }
        
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
        
        # Redis secret init job tolerations
        securityContext = {
          runAsNonRoot = true
        }
      }
      
      # Redis secret init job
      redisSecretInit = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      # Dex server tolerations
      dex = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      # Notifications controller tolerations
      notifications = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
      }
      
      configs = {
        params = {
          "server.insecure" = true  # For internal use
        }
      }
    })
  ]

  depends_on = [
    helm_release.esign_platform
  ]
}

# 3. ArgoCD Apps (Optional - Auto-deploy Applications)
resource "helm_release" "argocd_apps" {
  count = var.enable_argocd_apps ? 1 : 0

  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.2"
  namespace  = "platform-tools"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      applications = {}  # Configure your applications here
    })
  ]

  depends_on = [
    helm_release.argocd
  ]
}

