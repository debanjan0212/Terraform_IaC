# ESign EKS Platform - Terraform Infrastructure

**Production-grade Kubernetes platform on AWS EKS with monitoring, CI/CD, and API gateway**

---

## 📋 Overview

This project provisions a complete enterprise-ready Kubernetes platform on AWS EKS using Terraform, including all necessary infrastructure components (storage, networking, monitoring, CI/CD) for running production workloads.

**Key Stats:**
- **EKS Version**: 1.33
- **Region**: ap-southeast-1 (Singapore)
- **Terraform Files**: 16 organized files
- **Helm Charts**: 15 deployed applications
- **Deployment Time**: ~25-30 minutes

---

## 🏗️ Architecture Approach

### **1. Environment-Specific Structure**
```
environments/dev/          # All infrastructure code in one environment directory
├── 00-versions.tf         # Terraform/provider versions
├── 01-backend.tf          # State management (S3 + DynamoDB lock)
├── 02-providers.tf        # AWS, Kubernetes, Helm providers
├── 03-variables.tf        # Input variables with validation
├── 04-locals.tf           # Computed values and common tags
├── 05-vpc.tf              # Networking (VPC, subnets, NAT)
├── 06-eks.tf              # EKS cluster + 2 node groups
├── 07-iam-irsa.tf         # IAM roles for service accounts (security)
├── 08-namespaces.tf       # Kubernetes namespaces
├── 09-helm-core.tf        # Core infrastructure (storage, ingress, Karpenter)
├── 10-outputs.tf          # Cluster info and access commands
├── 11-ebs-volumes.tf      # EBS volumes (always pre-created)
├── 12-efs.tf              # EFS filesystem (shared storage)
├── 13-s3-loki.tf          # S3 bucket for logs
├── 14-helm-monitoring.tf  # Prometheus, Grafana, Loki
└── 15-helm-cicd.tf        # Jenkins, ArgoCD
```

`terraform.tfvars` is not in the repo (`.gitignore` ignores `*.tfvars`). Create it yourself if you want to override defaults.

**Why this structure?**
- ✅ Numbered files show clear deployment order
- ✅ Logical separation by function (networking → compute → apps)
- ✅ Easy to understand and maintain
- ✅ Can replicate for preprod/prod by copying folder

---

## 🎯 Core Design Decisions

### **1. Two-Tier Node Architecture**

| Node Group | Type | Count | Purpose | Taint |
|------------|------|-------|---------|-------|
| **Platform** | m5.xlarge | 3 (min) - 7 (max) | Monitoring, CI/CD, API Gateway | `platform=true:NoSchedule` |
| **Application** | m5.xlarge | 10 (min) - 20 (max) | User applications | `application=true:NoSchedule` |

**Why taints?**
- Isolates resource-heavy infrastructure from application workloads
- Prevents platform services from being evicted
- Ensures consistent performance

### **2. Native Terraform Modules (No Custom Modules)**

```hcl
# Using official AWS modules
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.15"
  ...
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.31"
  ...
}
```

**Why?**
- Battle-tested and maintained by AWS/community
- No need to reinvent the wheel
- Easier for new team members to understand

### **3. IRSA for All AWS Access (No AWS Keys in Code)**

```hcl
# Example: EBS CSI Driver needs AWS permissions (07-iam-irsa.tf)
module "ebs_csi_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48"

  role_name             = "${local.cluster_name}-ebs-csi-driver"
  attach_ebs_csi_policy = true

  oidc_providers = {
    ex = {
      provider_arn = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }
}
```

**Security Benefits:**
- No AWS keys in config files
- Automatic credential rotation
- Fine-grained permissions per service
- Audit trail in CloudTrail

### **4. Feature Flags for Everything**

```hcl
# In terraform.tfvars - toggle Helm components on/off
enable_monitoring_stack = true
enable_jenkins          = true
enable_kong             = true
```

The `esign-platform` chart, EBS volumes, EFS and the Loki S3 bucket have no toggle. The platform chart creates cert-manager and External Secrets objects, so it needs those two toggles left on. It creates its Karpenter objects only when `enable_karpenter = true`.

**Benefits:**
- Easy to test incrementally
- Disable unused components to save costs
- No code changes needed

---

## 📦 What's Deployed (15 Components)

### **Infrastructure Foundation**
1. **VPC** - Private networking with 3 AZs, single NAT Gateway, no VPC endpoints
2. **EKS Cluster** - Kubernetes 1.33 with 2 managed node groups
3. **EBS CSI Driver** - Dynamic volume provisioning (via Helm)
4. **EFS CSI Driver** - Shared filesystem storage
5. **AWS Load Balancer Controller** - Creates ALB/NLB automatically
6. **Metrics Server** - Pod/node metrics for auto-scaling

### **Security & Automation**
7. **Cert Manager** - Automatic TLS certificate management
8. **External Secrets Operator** - Sync secrets from AWS Secrets Manager
9. **Karpenter** - Intelligent node auto-scaling

### **Networking**
10. **Ingress NGINX** - Internal ingress controller
11. **Kong API Gateway** - External API gateway (internet-facing NLB)

### **Observability**
12. **Prometheus** - Metrics collection and alerting
13. **Grafana** - Metrics visualization dashboards
14. **Loki + Promtail** - Centralized log aggregation

### **CI/CD**
15. **Jenkins** - Build automation server
16. **ArgoCD** - GitOps deployment automation

### **Custom Platform Chart**
17. **esign-platform** - Custom Helm chart containing:
   - StorageClasses (gp3, gp3-encrypted, efs)
   - Karpenter NodePools and EC2NodeClasses
   - Cert-Manager ClusterIssuers
   - External Secrets ClusterSecretStores

---

## 🔐 Security Implementation

### **IRSA Roles Created (7 total)**
1. **ebs-csi-controller** → Create/attach EBS volumes
2. **efs-csi-controller** → Mount EFS filesystems
3. **aws-load-balancer-controller** → Manage ALB/NLB
4. **external-secrets** → Read AWS Secrets Manager
5. **cert-manager** → Update Route53 for DNS challenges
6. **karpenter** → Launch/terminate EC2 instances
7. **loki** → Write logs to S3 bucket

### **Network Security**
- Private subnets for all workloads
- No VPC endpoints; AWS API traffic leaves through the NAT gateway
- Security groups managed by AWS Load Balancer Controller
- VPC Flow Logs to CloudWatch (7-day retention)

---

## 💾 Storage Strategy

### **Dynamic Provisioning (Current)**
- All apps use PVCs → StorageClasses auto-create EBS volumes
- Simplified for testing: volumes deleted on `terraform destroy`
- StorageClasses: `gp3`, `gp3-encrypted`, `efs` (none is marked as the cluster default)

### **Static Provisioning (Always Created)**
- `11-ebs-volumes.tf` always pre-creates 6 EBS volumes, and `09-helm-core.tf` always creates PVs for them (`persistentVolumeReclaimPolicy: Retain`)
- The Prometheus, Grafana, Alertmanager and Loki charts request their own dynamic volumes, so these PVs may stay unbound
- Uncomment `lifecycle { prevent_destroy = true }` to protect data

---

## 🚀 Quick Start

### **Prerequisites**
```bash
# Install required tools
terraform >= 1.6
aws-cli >= 2.0
kubectl >= 1.28
helm >= 3.12

# Configure AWS credentials
aws configure
export AWS_DEFAULT_REGION=ap-southeast-1
```

### **Deploy Everything**
```bash
cd environments/dev

# Initialize and deploy
terraform init
terraform plan
terraform apply  # Takes ~25-30 minutes

# Configure kubectl
aws eks update-kubeconfig --name esign-terraform-dev --region ap-southeast-1

# Verify
kubectl get nodes
kubectl get pods -A
helm list -A
```

### **Access Services**
```bash
# Grafana (monitoring dashboards)
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# Open: http://localhost:3000 (user admin; the password is generated, see Secrets, state and API access below)

# Jenkins (CI/CD)
kubectl port-forward -n platform-tools svc/jenkins 8080:8080
# Get password: kubectl get secret -n platform-tools jenkins -o jsonpath="{.data.jenkins-admin-password}" | base64 -d

# ArgoCD (GitOps)
kubectl port-forward -n platform-tools svc/argocd-server 8080:80
# Get password: kubectl get secret -n platform-tools argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

---

## 💰 Cost Analysis

### **Monthly Estimate (Dev Environment)**
| Component | Details | Monthly Cost |
|-----------|---------|--------------|
| EKS Control Plane | 1 cluster | $73 |
| Platform Nodes | 3x m5.xlarge (on-demand) | $420 |
| Application Nodes | 10x m5.xlarge (on-demand) | $1,400 |
| NAT Gateway | 1x (single for dev) | $33 |
| Storage | EBS (~500GB gp3) + EFS | $40 |
| Load Balancers | 2-3 NLBs | $30 |
| Data Transfer | Minimal | $20 |
| **Total** | | **~$2,016/month** |

### **Cost Optimization (Immediate)**
```hcl
# 1. Use Spot instances for app nodes (70% savings = ~$980/mo saved!)
capacity_type = "SPOT"  # Changes $1,400 → $420/mo for app nodes

# 2. Scale down when not in use (min_size/desired_size of "application" in 06-eks.tf)
desired_size = 5  # Saves $700/mo (50% reduction)

# 3. Use smaller instance type if workload allows
instance_types = ["t3.xlarge"]  # Saves ~$700/mo vs m5.xlarge

# 4. Auto-shutdown off-hours (saves 73% of compute)
# Use AWS Instance Scheduler or Lambda
```

**Potential savings: 60-80% for dev environments (~$1,200-1,600/mo)**

---

## 🔧 Key Configurations

### **VPC Layout**
```
172.20.0.0/16
├── Private: 172.20.0.0/20   (ap-southeast-1a) - Apps
├── Private: 172.20.16.0/20  (ap-southeast-1b) - Apps
├── Private: 172.20.32.0/20  (ap-southeast-1c) - Apps
├── Public:  172.20.101.0/24 (ap-southeast-1a) - NAT/LB
├── Public:  172.20.102.0/24 (ap-southeast-1b) - NAT/LB
└── Public:  172.20.103.0/24 (ap-southeast-1c) - NAT/LB
```

### **EKS Add-ons (Native)**
- VPC-CNI: v1.18.5-eksbuild.1
- CoreDNS: v1.11.3-eksbuild.1
- Kube-Proxy: most recent (`most_recent = true`)
- Pod Identity Agent: v1.3.4-eksbuild.1

### **Storage Classes**
- **gp3** - gp3, encrypted, `WaitForFirstConsumer`, volume expansion on (not the cluster default)
- **gp3-encrypted** - Same settings as `gp3`
- **efs** - Shared storage for ReadWriteMany

---

## 🐛 Common Issues & Fixes

### **1. Pods Pending (No Tolerations)**
```bash
# Error: "node(s) had untolerated taint"
# Fix: Add to Helm values
tolerations:
  - key: "platform"  # or "application"
    operator: "Equal"
    value: "true"
    effect: "NoSchedule"
```

### **2. PVC Pending (No StorageClass)**
```bash
# Fix: Ensure storageClassName is set
persistence:
  storageClassName: gp3
  size: 10Gi
```

### **3. Helm Release Failed**
```bash
# Check status
helm list -A --all

# Uninstall if stuck
helm uninstall <release> -n <namespace>

# Reapply Terraform
terraform apply
```

### **4. State Locked**
```bash
terraform force-unlock <lock-id>
```

---

## 🚨 Production Readiness

### **Before Going to Production**
- [ ] Create the S3 state bucket and DynamoDB lock table that `01-backend.tf` already points to
- [ ] Multi-NAT Gateway (one per AZ)
- [x] Generate the Grafana, Jenkins and Kong PostgreSQL passwords (Terraform `random_password`)
- [ ] Enable `prevent_destroy` on storage resources
- [ ] Configure Prometheus alerts
- [ ] Set up backup strategy (Velero)
- [ ] Implement Network Policies
- [ ] Enable Pod Security Standards
- [ ] Configure resource quotas per namespace
- [ ] Document runbooks and disaster recovery

---

## 📊 Monitoring Setup

### **Pre-configured Dashboards**
- Kubernetes Cluster Overview
- Node Exporter Metrics
- Pod Resource Usage
- Prometheus Stats

### **Log Aggregation**
- **Loki**: Stores logs in S3 (Standard-IA after 30 days, deleted after 90 days)
- **Promtail**: DaemonSet collecting logs from all pods
- **Query**: Via Grafana → Explore → Loki data source

---

## 🎓 Key Learnings

### **Why This Approach?**
1. **Simplicity**: Flat file structure, numbered for clarity
2. **Scalability**: Managed node groups today; Karpenter once its queue and node role are added
3. **Security**: IRSA for everything, no AWS keys in code
4. **Observability**: Full monitoring/logging stack from day 1
5. **Cost-Effective**: Feature flags to disable unused components

### **Challenges Solved**
1. **Toleration Errors** → Added to all Helm releases via `values` blocks
2. **PVC Binding Issues** → Dynamic provisioning with StorageClasses
3. **Destroy Failures** → The Loki S3 bucket has no `force_destroy`; empty it (all versions) before `terraform destroy`
4. **Version Compatibility** → Locked EKS module to v20.31, tested addon versions

### **What Makes This Production-Grade?**
- ✅ High availability (multi-AZ)
- ✅ Security best practices (IRSA, private subnets)
- ✅ Complete observability (metrics + logs)
- ✅ Automated deployments (CI/CD ready)
- ✅ Cost: one NAT gateway; all capacity is on-demand (Karpenter is off by default)
- ✅ Disaster recovery ready (persistent storage)

---

## 📚 Further Reading

- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [Terraform EKS Module Docs](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws)
- [Karpenter Documentation](https://karpenter.sh/)
- [IRSA Deep Dive](https://docs.aws.amazon.com/eks/latest/userguide/iam-roles-for-service-accounts.html)

---

**Built with:** Terraform 1.6+ • AWS EKS 1.33 • Helm 3 • Official AWS Modules  
**Last Updated:** October 2025

## 🔐 Secrets, state and API access

- **Generated passwords.** Terraform generates the Kong PostgreSQL, Grafana and Jenkins admin passwords with `random_password`. No password is written in the code. Generated values are stored in Terraform state, so the state bucket must stay encrypted and private: keep `encrypt = true` in `01-backend.tf`, block public access on the bucket, and give read access only to the people and pipelines that run Terraform. To read them:

  ```bash
  kubectl -n kong get secret kong-postgresql -o jsonpath='{.data.password}' | base64 -d
  kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d
  kubectl -n platform-tools get secret jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d
  ```

- **EKS API allow-list.** `cluster_endpoint_public_access_cidrs` has no default. Set it to the CIDR blocks that may reach the public API endpoint, including the address you run Terraform from. An empty list turns the public endpoint off. Terraform then has to run from inside the VPC (VPN or bastion), because the Helm and Kubernetes providers talk to the API.
- **cert-manager's Route 53 scope.** `hosted_zone_ids` lists the hosted zones cert-manager may change records in. While `enable_cert_manager = true`, plan stops if the list is empty.
- **Karpenter is off by default.** The chart and its controller role are in the code, but the SQS interruption queue, the node IAM role and its EKS access entry, and the `karpenter.sh/discovery` tag on the node security group are not. The managed node groups in `06-eks.tf` run everything. The `esign-platform` chart renders its EC2NodeClass and NodePool only when Karpenter is on, and that EC2NodeClass expects a node role named `KarpenterNodeRole-<cluster name>`. To use Karpenter, add the `terraform-aws-modules/eks/aws//modules/karpenter` submodule, point the chart at its queue and roles, then set `enable_karpenter = true`.

Smallest `terraform.tfvars`:

```hcl
cluster_endpoint_public_access_cidrs = ["203.0.113.10/32"]
hosted_zone_ids                      = ["Z0123456789ABCDEFGHIJ"]
```
