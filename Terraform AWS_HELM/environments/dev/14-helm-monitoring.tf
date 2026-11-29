# Monitoring Stack Helm Charts
# Prometheus, Grafana, Alertmanager, Loki, and Promtail

# 1. Kube-Prometheus-Stack (Prometheus + Grafana + Alertmanager)
resource "random_password" "grafana_admin" {
  count = var.enable_monitoring_stack ? 1 : 0

  length  = 24
  special = false # Helm --set parsing splits on commas and treats backslashes as escapes
}

resource "helm_release" "kube_prometheus_stack" {
  count = var.enable_monitoring_stack ? 1 : 0

  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "65.0.0"
  namespace  = "monitoring"

  create_namespace = false  # Created by esign-platform chart
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 900  # 15 minutes (large chart)

  values = [
    yamlencode({
      # Prometheus Configuration
      prometheus = {
        prometheusSpec = {
          retention = "30d"
          storageSpec = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = "gp3"
                accessModes = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "50Gi"
                  }
                }
# volumeName = "prometheus"  # Removed - StatefulSets use dynamic naming
              }
            }
          }
          resources = {
            requests = {
              cpu    = "500m"
              memory = "2Gi"
            }
            limits = {
              cpu    = "2"
              memory = "4Gi"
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
      }
      
      # Prometheus Operator tolerations (main + admission webhook)
      prometheusOperator = {
        nodeSelector = {
          nodegroup = "platform"
        }
        tolerations = [{
          key      = "platform"
          value    = "true"
          operator = "Equal"
          effect   = "NoSchedule"
        }]
        admissionWebhooks = {
          patch = {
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
        }
      }
      
      # Kube-state-metrics tolerations
      kube-state-metrics = {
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
      
      # Grafana Configuration
      grafana = {
        enabled = true
        persistence = {
          enabled          = true
          storageClassName = "gp3"
          accessModes      = ["ReadWriteOnce"]
          size             = "10Gi"
# volumeName       = "grafana"  # Removed - let it bind dynamically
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
        service = {
          type = "LoadBalancer"
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type" = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-scheme" = "internal"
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
      
      # Alertmanager Configuration
      alertmanager = {
        alertmanagerSpec = {
          storage = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = "gp3"
                accessModes = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "10Gi"
                  }
                }
# volumeName = "alertmanager"  # Removed - StatefulSets use dynamic naming
              }
            }
          }
          resources = {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
            limits = {
              cpu    = "500m"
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
      }
    })
  ]

  set_sensitive {
    name  = "grafana.adminPassword"
    value = random_password.grafana_admin[0].result
    type  = "string"
  }

  depends_on = [
    helm_release.esign_platform
  ]
}

# 2. Loki (Log Aggregation with S3 Backend)
resource "helm_release" "loki" {
  count = var.enable_loki ? 1 : 0

  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = "6.21.0"
  namespace  = "monitoring"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      deploymentMode = "SingleBinary"
      
      # Disable all components except singleBinary
      read = {
        replicas = 0
      }
      write = {
        replicas = 0
      }
      backend = {
        replicas = 0
      }
      chunksCache = {
        enabled = false
      }
      resultsCache = {
        enabled = false
      }
      gateway = {
        enabled = false
      }
      
      loki = {
        auth_enabled = false
        commonConfig = {
          replication_factor = 1
        }
        storage = {
          type = "s3"
          bucketNames = {
            chunks = aws_s3_bucket.loki.id
            ruler  = aws_s3_bucket.loki.id
          }
          s3 = {
            region = var.aws_region
          }
        }
        schemaConfig = {
          configs = [{
            from         = "2024-01-01"
            store        = "tsdb"
            object_store = "s3"
            schema       = "v13"
            index = {
              prefix = "index_"
              period = "24h"
            }
          }]
        }
      }
      
      singleBinary = {
        replicas = 1
        persistence = {
          enabled       = true
          storageClass  = "gp3"  # Changed from storageClassName
          size          = "30Gi"
          accessModes   = ["ReadWriteOnce"]
        }
        resources = {
          requests = {
            cpu    = "500m"
            memory = "1Gi"
          }
          limits = {
            cpu    = "2"
            memory = "2Gi"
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
      
      # Service Account with IRSA
      serviceAccount = {
        create = true
        name   = "loki"
        annotations = {
          "eks.amazonaws.com/role-arn" = module.loki_irsa_role[0].iam_role_arn
        }
      }
    })
  ]

  depends_on = [
    helm_release.esign_platform,
    module.loki_irsa_role
  ]
}

# 3. Promtail (Log Collector - DaemonSet)
resource "helm_release" "promtail" {
  count = var.enable_loki ? 1 : 0

  name       = "promtail"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "promtail"
  version    = "6.16.6"
  namespace  = "monitoring"

  create_namespace = false
  atomic           = true
  cleanup_on_fail  = true
  wait             = true
  timeout          = 600

  values = [
    yamlencode({
      config = {
        clients = [{
          url = "http://loki:3100/loki/api/v1/push"
        }]
      }
      
      resources = {
        requests = {
          cpu    = "100m"
          memory = "128Mi"
        }
        limits = {
          cpu    = "200m"
          memory = "256Mi"
        }
      }
      
      # DaemonSet runs on all nodes - tolerate all taints
      tolerations = [
        {
          key      = "platform"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        },
        {
          key      = "application"
          operator = "Equal"
          value    = "true"
          effect   = "NoSchedule"
        }
      ]
    })
  ]

  depends_on = [
    helm_release.loki
  ]
}

