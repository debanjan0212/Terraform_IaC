# ESign Terraform Infrastructure

Complete Terraform project for ESign platform on AWS EKS 1.33 with comprehensive infrastructure setup.

## 🏗️ Project Structure

```
Terraform AWS_Basic/
├── environments/
│   └── dev/
│       ├── 00-versions.tf          # Terraform and provider versions
│       ├── 01-backend.tf           # S3 backend configuration (DynamoDB lock)
│       ├── 02-providers.tf         # AWS, Kubernetes, Helm providers
│       ├── 03-variables.tf         # Variable definitions
│       ├── 04-locals.tf            # Local variables and calculations
│       ├── 05-vpc.tf               # VPC module configuration
│       ├── 06-eks.tf               # EKS cluster, EKS add-ons, node groups
│       ├── 07-iam-irsa.tf          # IAM roles for service accounts
│       ├── 08-namespaces.tf        # Kubernetes namespaces
│       ├── 09-helm-core.tf         # Core infrastructure Helm charts
│       └── 10-outputs.tf           # Resource outputs
└── README.md
```

`terraform.tfvars` is not in the repo (`.gitignore` ignores `*.tfvars`). Create it yourself if you want to override defaults.

## 🎯 Key Features

### ✅ **EKS 1.33 with EKS-managed Add-ons**
- Add-ons are set in `cluster_addons` in `06-eks.tf`: vpc-cni, kube-proxy, eks-pod-identity-agent, coredns
- kube-proxy uses `most_recent = true`; the others have explicit versions
- The EBS CSI driver is installed by Helm, not as an EKS add-on

### ✅ **VPC Configuration**
- **CIDR**: 172.20.0.0/16
- **Private Subnets**: 172.20.0.0/20, 172.20.16.0/20, 172.20.32.0/20
- **Public Subnets**: 172.20.101.0/24, 172.20.102.0/24, 172.20.103.0/24
- **Single NAT Gateway** (cost optimization for dev)
- **VPC Endpoints**: None (not configured in `05-vpc.tf`)
- **VPC Flow Logs**: CloudWatch Logs with 7-day retention

### ✅ **EKS Cluster Configuration**
- **Name**: esign-terraform-dev
- **Version**: 1.33
- **Admin Access**: The IAM identity that runs `terraform apply` (`enable_cluster_creator_admin_permissions = true`). The `cluster_admin_arns` access entry is commented out.
- **IRSA**: Enabled for all AWS service access
- **Node Groups**: `platform` (1 × t3.medium) and `application` (2 × t3.medium)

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
├── 172.20.0.0/20   (Private - ap-southeast-1a)
├── 172.20.16.0/20  (Private - ap-southeast-1b)
├── 172.20.32.0/20  (Private - ap-southeast-1c)
├── 172.20.101.0/24 (Public - ap-southeast-1a)
├── 172.20.102.0/24 (Public - ap-southeast-1b)
└── 172.20.103.0/24 (Public - ap-southeast-1c)
```

### EKS Add-ons Versions
- **VPC CNI**: v1.18.5-eksbuild.1
- **Kube Proxy**: most recent (`most_recent = true`)
- **Pod Identity Agent**: v1.3.4-eksbuild.1
- **CoreDNS**: v1.11.3-eksbuild.1
- **EBS CSI Driver**: Helm chart 2.37.0 (the EKS add-on block is commented out)

### Node Group Configuration
| | platform | application |
|---|---|---|
| Instance type | t3.medium, on-demand | t3.medium, on-demand |
| Size (min / desired / max) | 1 / 1 / 2 | 2 / 2 / 4 |
| Disk | 50 GB gp3, 1000 IOPS, 125 throughput, encrypted | Same |
| Labels | `nodegroup=platform` | `nodegroup=application` |
| Taints | `platform=true:NoSchedule` | `application=true:NoSchedule` |

## 🔐 Security Features

### IAM Policies
- **Least Privilege**: Each service has minimal required permissions
- **IRSA**: All AWS access uses IAM roles for service accounts
- **Resource Scoping**: Policies scoped to specific resources where possible

### Network Security
- **Private Subnets**: Application workloads in private subnets
- **Public Subnets**: Load balancers and NAT gateways only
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
2. Create `terraform.tfvars` with environment-specific values (set `vpc_cidr`; subnets are computed in `04-locals.tf`)
3. Update `environment` and `cluster_name` in `04-locals.tf`
4. Update backend configuration in `01-backend.tf`

### Adding New Services
1. Add service configuration to `09-helm-core.tf`
2. Create corresponding IRSA role in `07-iam-irsa.tf`
3. Update variables in `03-variables.tf` if needed

### Modifying Infrastructure
1. Update the appropriate Terraform files
2. Run `terraform plan` to review changes
3. Apply changes with `terraform apply`

## 🔍 Troubleshooting

### Common Issues
1. **Add-on Creation Order**: Ensure add-ons are created in correct order
2. **IRSA Role Dependencies**: Wait for EKS cluster to be ready before creating IRSA roles
3. **Node Group Dependencies**: Helm charts depend on the EKS managed node groups
4. **Karpenter IRSA**: `07-iam-irsa.tf` refers to a node group named `initial`, which does not exist. Set `enable_karpenter = false` or point it at `platform`/`application`

### Useful Commands
```bash
# Check Terraform state
terraform state list

# Check EKS cluster status
aws eks describe-cluster --name esign-terraform-dev --region ap-southeast-1

# Check node groups
aws eks list-nodegroups --cluster-name esign-terraform-dev --region ap-southeast-1

# Check add-ons
aws eks list-addons --cluster-name esign-terraform-dev --region ap-southeast-1

# Check Helm releases
helm list --all-namespaces
```

## 📝 Important Notes

1. **Add-on Ordering**: Critical for proper cluster functionality
2. **Node Scheduling**: All platform services scheduled on the `platform` node group
3. **Cost Optimization**: Single NAT gateway for dev environment
4. **Security**: All AWS access uses IRSA, no AWS keys in code. The Kong PostgreSQL password is a plain value in `09-helm-core.tf`; change it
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
