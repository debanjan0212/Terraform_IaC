# Kubernetes Namespaces
resource "kubernetes_namespace" "dev" {
  metadata {
    name = "dev"
    labels = {
      name        = "dev"
      environment = "dev"
      managed_by  = "terraform"
    }
  }
}

resource "kubernetes_namespace" "kong" {
  metadata {
    name = "kong"
    labels = {
      name        = "kong"
      environment = "dev"
      managed_by  = "terraform"
    }
  }
}

resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = "monitoring"
    labels = {
      name        = "monitoring"
      environment = "dev"
      managed_by  = "terraform"
    }
  }
}

resource "kubernetes_namespace" "platform_tools" {
  metadata {
    name = "platform-tools"
    labels = {
      name        = "platform-tools"
      environment = "dev"
      managed_by  = "terraform"
    }
  }
}
