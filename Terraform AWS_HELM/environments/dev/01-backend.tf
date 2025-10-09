# Backend configuration for Terraform state
# Using local backend for testing - change to S3 for production
terraform {
  backend "s3" {
    bucket         = "esign-terraform-state-dev"
    key            = "dev/terraform.tfstate"
    region         = "ap-southeast-1"
    dynamodb_table = "esign-terraform-locks-dev"
    encrypt        = true
  }
}
