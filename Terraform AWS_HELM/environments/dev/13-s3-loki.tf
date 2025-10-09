# S3 Bucket for Loki Log Storage
# Loki uses S3 as backend for long-term log retention

resource "aws_s3_bucket" "loki" {
  bucket = "${local.cluster_name}-loki-storage"

  tags = merge(local.common_tags, {
    Name      = "${local.cluster_name}-loki-storage"
    Component = "monitoring"
    Application = "loki"
  })

  # UNCOMMENT FOR PRODUCTION: Prevents accidental deletion of data
  # lifecycle {
  #   prevent_destroy = true
  # }
}

# Enable versioning for data protection
resource "aws_s3_bucket_versioning" "loki" {
  bucket = aws_s3_bucket.loki.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "loki" {
  bucket = aws_s3_bucket.loki.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Block public access
resource "aws_s3_bucket_public_access_block" "loki" {
  bucket = aws_s3_bucket.loki.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle policy for cost optimization
resource "aws_s3_bucket_lifecycle_configuration" "loki" {
  bucket = aws_s3_bucket.loki.id

  rule {
    id     = "delete-old-logs"
    status = "Enabled"
    
    filter {}  # Apply to all objects

    expiration {
      days = 90  # Keep logs for 90 days
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  rule {
    id     = "transition-to-ia"
    status = "Enabled"
    
    filter {}  # Apply to all objects

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }
}

# Output
output "loki_s3_bucket_name" {
  description = "S3 bucket name for Loki logs"
  value       = aws_s3_bucket.loki.id
}

output "loki_s3_bucket_arn" {
  description = "S3 bucket ARN for Loki logs"
  value       = aws_s3_bucket.loki.arn
}

