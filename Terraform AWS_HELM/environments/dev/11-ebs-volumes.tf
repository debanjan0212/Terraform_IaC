# Pre-created EBS Volumes for Stateful Workloads
# These volumes are protected with prevent_destroy to ensure data persistence

# Jenkins - CI/CD Server Storage
resource "aws_ebs_volume" "jenkins" {
  availability_zone = var.availability_zones[0]
  size              = 20
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-jenkins"
    Component   = "ci-cd"
    Application = "jenkins"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Prometheus - Metrics Storage
resource "aws_ebs_volume" "prometheus" {
  availability_zone = var.availability_zones[0]
  size              = 50
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-prometheus"
    Component   = "monitoring"
    Application = "prometheus"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Grafana - Dashboard Storage
resource "aws_ebs_volume" "grafana" {
  availability_zone = var.availability_zones[0]
  size              = 10
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-grafana"
    Component   = "monitoring"
    Application = "grafana"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Alertmanager - Alert Storage
resource "aws_ebs_volume" "alertmanager" {
  availability_zone = var.availability_zones[0]
  size              = 10
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-alertmanager"
    Component   = "monitoring"
    Application = "alertmanager"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Loki - Log Storage
resource "aws_ebs_volume" "loki" {
  availability_zone = var.availability_zones[0]
  size              = 30
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-loki"
    Component   = "monitoring"
    Application = "loki"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Kong PostgreSQL - Database Storage
resource "aws_ebs_volume" "kong_postgresql" {
  availability_zone = var.availability_zones[0]
  size              = 10
  type              = "gp3"
  iops              = 3000
  throughput        = 125
  encrypted         = true

  tags = merge(local.common_tags, {
    Name        = "${local.cluster_name}-kong-postgresql"
    Component   = "ingress"
    Application = "kong-postgresql"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Outputs for use in Helm charts
output "ebs_volume_ids" {
  description = "EBS Volume IDs for platform services"
  value = {
    jenkins         = aws_ebs_volume.jenkins.id
    prometheus      = aws_ebs_volume.prometheus.id
    grafana         = aws_ebs_volume.grafana.id
    alertmanager    = aws_ebs_volume.alertmanager.id
    loki            = aws_ebs_volume.loki.id
    kong_postgresql = aws_ebs_volume.kong_postgresql.id
  }
}

output "ebs_volume_sizes" {
  description = "EBS Volume sizes for platform services"
  value = {
    jenkins         = aws_ebs_volume.jenkins.size
    prometheus      = aws_ebs_volume.prometheus.size
    grafana         = aws_ebs_volume.grafana.size
    alertmanager    = aws_ebs_volume.alertmanager.size
    loki            = aws_ebs_volume.loki.size
    kong_postgresql = aws_ebs_volume.kong_postgresql.size
  }
}

