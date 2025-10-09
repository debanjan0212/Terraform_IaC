# Terraform_IaC

This repo provides two baselines. Pick ONE and work entirely inside it:
- Terraform AWS_Basic: Minimal AWS Terraform (VPC + EKS + core add‑ons; no Helm)
- Terraform AWS_HELM: AWS Terraform + Helm-based platform structure (extra add‑ons)

## Prerequisites
- AWS account with IAM to create VPC, EKS, IAM, ALB, EBS/EFS, CloudWatch
- AWS CLI v2 (configured: aws configure)
- Terraform >= 1.8
- kubectl >= 1.28
- Helm >= 3.12 (only for Terraform AWS_HELM)

## How to Deploy

### Option 1: Terraform AWS_Basic
1. Create S3 bucket + DynamoDB table for remote state (recommended).
2. Edit: Terraform AWS_Basic/environments/dev/01-backend.tf (your bucket/table).
3. Edit: Terraform AWS_Basic/environments/dev/terraform.tfvars (region, VPC CIDR, toggles).
4. Provision:
   - cd "Terraform AWS_Basic/environments/dev"
   - terraform init
   - terraform plan -var-file=terraform.tfvars
   - terraform apply -var-file=terraform.tfvars
5. Access cluster:
   - aws eks update-kubeconfig --name <cluster_name> --region <region>
   - kubectl get nodes -A

### Option 2: Terraform AWS_HELM
1. Backend + tfvars as above under Terraform AWS_HELM/environments/dev.
2. (Optional) Customize Helm values: Terraform AWS_HELM/helm/charts/esign-platform/values.yaml
3. Provision:
   - cd "Terraform AWS_HELM/environments/dev"
   - terraform init
   - terraform plan -var-file=terraform.tfvars
   - terraform apply -var-file=terraform.tfvars
4. (Optional) Manage the platform chart with your Helm workflow after apply.

## Cost Overview (ap-southeast-1, rough monthly)
- Base dev (both options):
  - EKS control plane: ~$74
  - 2 × t3.medium nodes: ~$60–70
  - EBS volumes: ~$5–10
  - ALB/NLB: ~$20–30 + usage (LCUs/GB)
  - CloudWatch logs/metrics: ~$5–15
  - Approx total: ~$160–220+
- Extra if using AWS_HELM features (when enabled):
  - EFS: ~$6–20+ (storage/throughput)
  - More controllers/ALBs/monitoring storage: variable

Tips: keep node groups small, disable unused add‑ons, prefer Spot/Savings Plans, and tag resources.

## Structure
main
├─ README.md
├─ Terraform AWS_Basic/
│  └─ environments/dev/...
└─ Terraform AWS_HELM/
   ├─ environments/dev/...
   └─ helm/charts/esign-platform/...

## Teardown
From the chosen environment directory:
- terraform destroy -var-file=terraform.tfvars
