# ESign Terraform Infrastructure

Complete Terraform project for ESign platform on AWS EKS 1.33 with comprehensive infrastructure setup.

## 🏗️ Project Structure

```
esign-terraform/
├── environments/
│   └── dev/
│       ├── backend.tf              # S3 backend configuration
│       ├── providers.tf            # AWS, Kubernetes, Helm providers
│       ├── variables.tf            # Variable definitions
│       ├── locals.tf               # Local variables and calculations
│       ├── terraform.tfvars        # Environment-specific values
│       ├── vpc.tf                  # VPC module configuration
│       ├── eks.tf                  # EKS cluster and node groups
│       ├── eks-addons.tf           # EKS add-ons with proper ordering
│       ├── iam-irsa.tf             # IAM roles for service accounts
│       ├── namespaces.tf           # Kubernetes namespaces
│       ├── helm-core.tf            # Core infrastructure Helm charts
│       └── outputs.tf              # Resource outputs
└── README.md
```

## 🎯 Key Features

### ✅ **EKS 1.33 with Proper Add-on Ordering**
- **BEFORE compute**: vpc-cni, kube-proxy, pod-identity-agent
- **AFTER compute**: coredns, ebs-csi-driver
- Explicit versions (no most_recent = true)
- Proper dependency management

### ✅ **VPC Configuration**
- **CIDR**: 172.20.0.0/16
- **Private Subnets**: 172.20.0.0/20, 172.20.16.0/20, 172.20.32.0/20
- **Public Subnets**: 172.20.101.0/24, 172.20.102.0/24, 172.20.103.0/24
- **Single NAT Gateway** (cost optimization for dev)
- **VPC Endpoints**: S3, ECR API/DKR, DynamoDB
- **VPC Flow Logs**: CloudWatch Logs with 7-day retention

### ✅ **EKS Cluster Configuration**
- **Name**: esign-terraform-dev
- **Version**: 1.33
- **Admin Access**: arn:aws:iam::751115992403:user/debanjan
- **IRSA**: Enabled for all AWS service access
- **Initial Node Group**: t3.xlarge for Karpenter controller

### ✅ **IAM IRSA Roles**
- **EBS CSI Driver**: Storage provisioning
- **EFS CSI Driver**: File system access
- **AWS Load Balancer Controller**: Load balancer management
- **External Secrets**: Secrets Manager access
- **Cert Manager**: Route53 DNS management
- **Karpenter**: Node provisioning and management

### ✅ **Kubernetes Namespaces**
- **dev**: Application workloads
- **kong**: API Gateway
- **monitoring**: Observability stack
- **platform-tools**: CI/CD tools

### ✅ **Core Infrastructure Helm Charts**
1. **AWS EBS CSI Driver** (2.37.0)
2. **AWS EFS CSI Driver** (3.1.2)
3. **AWS Load Balancer Controller** (1.10.1)
4. **Cert Manager** (v1.16.2)
5. **External Secrets Operator** (0.11.0)
6. **Metrics Server** (3.12.2)
7. **Karpenter** (1.7.1)
8. **Ingress NGINX** (Internal LoadBalancer)
9. **Kong API Gateway** (External LoadBalancer)

## 🚀 Quick Start

### Prerequisites
- Terraform >= 1.6
- AWS CLI configured with appropriate credentials
- kubectl
- Helm 3.x

### 1. Initialize Terraform
```bash
cd environments/dev
terraform init
```

### 2. Review Configuration
```bash
terraform plan
```

### 3. Deploy Infrastructure
```bash
terraform apply
```

### 4. Configure kubectl
```bash
aws eks update-kubeconfig --name esign-terraform-dev --region ap-southeast-1
```

## 🔧 Configuration Details

### VPC Network Layout
```
172.20.0.0/16 (VPC)
├── 172.20.0.0/20   (Private - ap-south-1a)
├── 172.20.16.0/20  (Private - ap-south-1b)
├── 172.20.32.0/20  (Private - ap-south-1c)
├── 172.20.101.0/24 (Public - ap-south-1a)
├── 172.20.102.0/24 (Public - ap-south-1b)
└── 172.20.103.0/24 (Public - ap-south-1c)
```

### EKS Add-ons Versions
- **VPC CNI**: v1.19.0-eksbuild.1
- **Kube Proxy**: v1.33.0-eksbuild.3
- **Pod Identity Agent**: v1.3.4-eksbuild.1
- **CoreDNS**: v1.12.0-eksbuild.1
- **EBS CSI Driver**: v1.37.0-eksbuild.1

### Node Group Configuration
- **Instance Type**: t3.xlarge
- **Disk Size**: 100 GB (gp3, 3000 IOPS, 125 throughput)
- **Labels**: karpenter.sh/controller = "true"
- **Taints**: None (Karpenter needs to schedule here)

## 🔐 Security Features

### IAM Policies
- **Least Privilege**: Each service has minimal required permissions
- **IRSA**: All AWS access uses IAM roles for service accounts
- **Resource Scoping**: Policies scoped to specific resources where possible

### Network Security
- **Private Subnets**: Application workloads in private subnets
- **Public Subnets**: Load balancers and NAT gateways only
- **VPC Endpoints**: Private access to AWS services
- **Security Groups**: Managed by EKS module

### Encryption
- **EBS Volumes**: Encrypted at rest
- **EKS Secrets**: Encrypted using AWS KMS
- **VPC Flow Logs**: Encrypted in CloudWatch

## 📊 Monitoring and Observability

### Built-in Monitoring
- **VPC Flow Logs**: Network traffic monitoring
- **CloudWatch Logs**: Centralized logging
- **Metrics Server**: Kubernetes metrics collection

### Ready for Additional Tools
- **Prometheus**: Can be deployed in monitoring namespace
- **Grafana**: Can be deployed in monitoring namespace
- **Loki**: Can be deployed for log aggregation

## 🛠️ Customization

### Adding New Environments
1. Copy the `dev` directory to new environment name
2. Update `terraform.tfvars` with environment-specific values
3. Update VPC CIDR blocks in `locals.tf`
4. Update backend configuration in `backend.tf`

### Adding New Services
1. Add service configuration to `helm-core.tf`
2. Create corresponding IRSA role in `iam-irsa.tf`
3. Update variables in `variables.tf` if needed

### Modifying Infrastructure
1. Update the appropriate Terraform files
2. Run `terraform plan` to review changes
3. Apply changes with `terraform apply`

## 🔍 Troubleshooting

### Common Issues
1. **Add-on Creation Order**: Ensure add-ons are created in correct order
2. **IRSA Role Dependencies**: Wait for EKS cluster to be ready before creating IRSA roles
3. **Node Group Dependencies**: Helm charts depend on initial node group
4. **VPC Endpoint Issues**: Verify subnet configurations

### Useful Commands
```bash
# Check Terraform state
terraform state list

# Check EKS cluster status
aws eks describe-cluster --name esign-terraform-dev --region ap-south-1

# Check node groups
aws eks list-nodegroups --cluster-name esign-terraform-dev --region ap-south-1

# Check add-ons
aws eks list-addons --cluster-name esign-terraform-dev --region ap-south-1

# Check Helm releases
helm list --all-namespaces
```

## 📝 Important Notes

1. **Add-on Ordering**: Critical for proper cluster functionality
2. **Node Scheduling**: All platform services scheduled on initial node group
3. **Cost Optimization**: Single NAT gateway for dev environment
4. **Security**: All AWS access uses IRSA, no hardcoded credentials
5. **Scalability**: Karpenter enables automatic node provisioning

## 🤝 Contributing

1. Create feature branches for changes
2. Test changes in development environment first
3. Update documentation as needed
4. Submit pull requests for review

## 📄 License
This project is licensed under the MIT License.

## 🔐 Secrets, state and API access

- **Generated passwords.** Terraform generates the Kong PostgreSQL password with `random_password`. No password is written in the code. Generated values are stored in Terraform state, so the state bucket must stay encrypted and private: keep `encrypt = true` in `01-backend.tf`, block public access on the bucket, and give read access only to the people and pipelines that run Terraform. To read them:

  ```bash
  kubectl -n kong get secret kong-postgresql -o jsonpath='{.data.password}' | base64 -d
  ```

- **EKS API allow-list.** `cluster_endpoint_public_access_cidrs` has no default. Set it to the CIDR blocks that may reach the public API endpoint, including the address you run Terraform from. An empty list turns the public endpoint off. Terraform then has to run from inside the VPC (VPN or bastion), because the Helm and Kubernetes providers talk to the API.
- **cert-manager's Route 53 scope.** `hosted_zone_ids` lists the hosted zones cert-manager may change records in. While `enable_cert_manager = true`, plan stops if the list is empty.
- **Karpenter is off by default.** The chart and its controller role are in the code, but the SQS interruption queue, the node IAM role and its EKS access entry, and the `karpenter.sh/discovery` tag on the node security group are not. The managed node groups in `06-eks.tf` run everything. To use Karpenter, add the `terraform-aws-modules/eks/aws//modules/karpenter` submodule, point the chart at its queue and roles, then set `enable_karpenter = true`.

Smallest `terraform.tfvars`:

```hcl
cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
hosted_zone_ids                      = ["Z0123456789ABCDEFGHIJ"]
```
