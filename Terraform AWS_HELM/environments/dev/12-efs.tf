# EFS Filesystem for Shared Application Storage
# This provides ReadWriteMany access for applications that need shared storage

# Security Group for EFS Mount Targets
resource "aws_security_group" "efs" {
  name_prefix = "${local.cluster_name}-efs-"
  description = "Security group for EFS mount targets"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description     = "NFS from EKS nodes"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [module.eks.node_security_group_id]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${local.cluster_name}-efs-sg"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# EFS Filesystem - Shared Storage
resource "aws_efs_file_system" "shared" {
  creation_token = "${local.cluster_name}-shared"
  encrypted      = true

  performance_mode = "generalPurpose"
  throughput_mode  = "bursting"

  tags = merge(local.common_tags, {
    Name      = "${local.cluster_name}-shared-efs"
    Component = "storage"
    Type      = "shared"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# EFS Mount Targets - One per AZ
resource "aws_efs_mount_target" "shared" {
  count = length(module.vpc.private_subnets)

  file_system_id  = aws_efs_file_system.shared.id
  subnet_id       = module.vpc.private_subnets[count.index]
  security_groups = [aws_security_group.efs.id]
}

# EFS Access Point for Applications (optional, for better isolation)
resource "aws_efs_access_point" "apps" {
  file_system_id = aws_efs_file_system.shared.id

  root_directory {
    path = "/apps"
    creation_info {
      owner_gid   = 1000
      owner_uid   = 1000
      permissions = "0755"
    }
  }

  posix_user {
    gid = 1000
    uid = 1000
  }

  tags = merge(local.common_tags, {
    Name = "${local.cluster_name}-apps-access-point"
  })
}

# Outputs
output "efs_filesystem_id" {
  description = "EFS filesystem ID for shared storage"
  value       = aws_efs_file_system.shared.id
}

output "efs_filesystem_dns_name" {
  description = "EFS filesystem DNS name"
  value       = aws_efs_file_system.shared.dns_name
}

output "efs_access_point_id" {
  description = "EFS access point ID for applications"
  value       = aws_efs_access_point.apps.id
}

