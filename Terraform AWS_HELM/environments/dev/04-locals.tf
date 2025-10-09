# Local variables
locals {
  environment  = "dev"
  cluster_name = "esign-terraform-dev"
  
  # Calculate subnet CIDRs using cidrsubnet
  private_subnets = [
    for k in range(3) : cidrsubnet(var.vpc_cidr, 4, k)
  ]
  
  public_subnets = [
    for k in range(3) : cidrsubnet(var.vpc_cidr, 8, k + 101)
  ]
  
  # Common tags applied to all resources
  common_tags = {
    Environment = "dev"
    Project     = "esign"
    ManagedBy   = "terraform"
    IaC         = "true"
  }
}
