# Terraform_IaC

Terraform that builds a dev Amazon EKS cluster in `ap-southeast-1`, in two versions: a core cluster (AWS_Basic) and the same cluster plus storage, monitoring and CI/CD (AWS_HELM).

Pick one folder and work only inside it. Each one is complete on its own.

| Folder | Use it when |
|---|---|
| `Terraform AWS_Basic/` | You want an EKS cluster with the core controllers. |
| `Terraform AWS_HELM/` | You want the full platform: monitoring, logs, Jenkins, Argo CD, and EBS, EFS and S3 storage. |

Both use the same cluster name (`esign-terraform-dev`), IAM role names and state key. Do not deploy both into one AWS account unless you change the cluster name in `04-locals.tf` and the backend in `01-backend.tf`.

## What each baseline creates

Everything here comes from `environments/dev/*.tf`. "Same" means the code is identical. Version numbers are Helm chart versions, except the EKS add-ons.

| Component | AWS_Basic | AWS_HELM |
|---|---|---|
| VPC | `172.20.0.0/16` across 3 AZs (`ap-southeast-1a`, `1b`, `1c`) | Same |
| Subnets | 3 private `/20` (`172.20.0.0`, `172.20.16.0`, `172.20.32.0`) and 3 public `/24` (`172.20.101.0`, `172.20.102.0`, `172.20.103.0`) | Same |
| NAT gateway | 1, shared by all private subnets | Same |
| VPC flow logs | To CloudWatch Logs, kept 7 days | Same |
| VPC endpoints | None | None |
| EKS cluster | Kubernetes `1.33`. API endpoint private and public. IRSA on. Runs in the private subnets | Same |
| EKS add-ons | `vpc-cni` v1.18.5-eksbuild.1 (prefix delegation on), `kube-proxy` (latest), `eks-pod-identity-agent` v1.3.4-eksbuild.1, `coredns` v1.11.3-eksbuild.1 (2 replicas on platform nodes) | Same |
| Node group `platform` | 1 × `t3.medium` (min 1, max 2) | 3 × `m5.xlarge` (min 3, max 7) |
| Node group `application` | 2 × `t3.medium` (min 2, max 4) | 10 × `m5.xlarge` (min 10, max 20) |
| Node settings | On-demand. 50 GB gp3 root disk (1000 IOPS, 125 MB/s, encrypted). IMDSv2 required. Taints `platform=true:NoSchedule` and `application=true:NoSchedule` | Same |
| IRSA roles | EBS CSI, EFS CSI, Load Balancer Controller, External Secrets, cert-manager, Karpenter | Same 6, plus Loki (S3 access) |
| Namespaces | `dev`, `kong`, `monitoring`, `platform-tools` | Same |
| Storage drivers | EBS CSI driver 2.37.0, EFS CSI driver 3.1.2 | Same |
| Load balancer controller | AWS Load Balancer Controller 1.10.1 | Same |
| Other controllers | cert-manager v1.16.2, External Secrets 0.11.0, metrics-server 3.12.2, Karpenter 1.7.1 | Same |
| Ingress | ingress-nginx 4.11.3 behind an internal NLB. Kong 2.41.1 behind an internet-facing NLB | Same, with Kong's bundled PostgreSQL set to `true` (8 GB gp3) |
| Platform chart | None | Local chart `esign-platform`: StorageClasses `gp3`, `gp3-encrypted`, `efs`; static PVs for the volumes below; a Let's Encrypt ClusterIssuer (Route53 DNS-01); a Secrets Manager ClusterSecretStore; a Karpenter EC2NodeClass and NodePool (on-demand c/m/r, 4, 8 or 16 vCPU, CPU limit 100) |
| EBS volumes | None | 6 gp3 volumes in the first AZ: Prometheus 50 GB, Loki 30 GB, Jenkins 20 GB, Grafana 10 GB, Alertmanager 10 GB, Kong PostgreSQL 10 GB |
| EFS | None | 1 encrypted file system, a mount target in each private subnet, access point `/apps` |
| S3 | None | Loki bucket `esign-terraform-dev-loki-storage`: versioned, AES256, public access blocked, Standard-IA after 30 days, deleted after 90 |
| Monitoring | metrics-server only | kube-prometheus-stack 65.0.0 (Prometheus with 30-day retention, Grafana, Alertmanager), Loki 6.21.0 (single binary, S3 backend), Promtail 6.16.6 |
| CI/CD | None | Jenkins 5.7.15, Argo CD 7.7.12, argocd-apps 2.0.2 (off by default) |
| Extra load balancers | None | Internal NLBs for Grafana, Jenkins and Argo CD |

```mermaid
flowchart LR
  VPC["VPC 172.20.0.0/16"] --> PUB["3 public subnets<br/>1 NAT gateway"]
  VPC --> PRIV["3 private subnets"]
  PRIV --> EKS["EKS cluster 1.33"]
  EKS --> ADDON["EKS add-ons<br/>vpc-cni, kube-proxy,<br/>coredns, pod-identity-agent"]
  EKS --> NGA["Node group: application"]
  EKS --> NGP["Node group: platform"]
  NGP --> CORE["Helm: LB controller, EBS/EFS CSI,<br/>cert-manager, External Secrets,<br/>metrics-server, Karpenter,<br/>ingress-nginx, Kong"]
  NGP -.->|AWS_HELM only| PLAT["Helm: esign-platform,<br/>Prometheus, Grafana, Loki,<br/>Jenkins, Argo CD"]
  PRIV -.->|AWS_HELM only| EFS["EFS mount targets"]
```

## Start here

### What you need

| Tool | Version | Notes |
|---|---|---|
| Terraform | `>= 1.6.0` | `required_version` in `00-versions.tf` |
| AWS provider | `~> 5.70` | `00-versions.tf`. `terraform init` downloads the providers and modules |
| Kubernetes provider | `~> 2.33` | `00-versions.tf` |
| Helm provider | `~> 2.15` | `00-versions.tf` |
| Modules | VPC `~> 5.15`, EKS `~> 20.31`, IAM `~> 5.48` | `05-vpc.tf`, `06-eks.tf`, `07-iam-irsa.tf` |
| AWS CLI | Not pinned | Used for the state bucket and kubeconfig |
| kubectl | Not pinned | Used to check the cluster |
| Helm CLI | Not pinned. Optional | Terraform installs the charts. You only need it for `helm list` |
| AWS account | Rights to create VPC, EC2, EKS, IAM, load balancers, CloudWatch Logs, S3 and DynamoDB (and EFS for AWS_HELM) | |

### Steps

1. **Go to your baseline's folder.** The folder names have spaces, so keep the quotes.

   ```bash
   cd "Terraform AWS_Basic/environments/dev"
   # or
   cd "Terraform AWS_HELM/environments/dev"
   ```

2. **Create the state bucket and lock table.** The code does not create them. `01-backend.tf` expects S3 bucket `esign-terraform-state-dev` and DynamoDB table `esign-terraform-locks-dev` in `ap-southeast-1`. S3 bucket names are global, so pick your own bucket name.

   ```bash
   BUCKET="your-state-bucket-name"
   TABLE="esign-terraform-locks-dev"
   REGION="ap-southeast-1"

   aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
     --create-bucket-configuration LocationConstraint="$REGION"
   aws s3api put-bucket-versioning --bucket "$BUCKET" \
     --versioning-configuration Status=Enabled
   aws dynamodb create-table --table-name "$TABLE" --region "$REGION" \
     --attribute-definitions AttributeName=LockID,AttributeType=S \
     --key-schema AttributeName=LockID,KeyType=HASH \
     --billing-mode PAY_PER_REQUEST
   ```

3. **Point the backend at them.** In `01-backend.tf`, set `bucket`, `dynamodb_table` and `region`. Terraform does not allow variables in this block, so this region is set apart from `aws_region`.

4. **Create `terraform.tfvars`.** The repo has none, because `.gitignore` ignores `*.tfvars`. Every variable has a default, so the file is optional. Set these on purpose anyway:

   ```hcl
   aws_region         = "ap-southeast-1"
   availability_zones = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"]
   vpc_cidr           = "172.20.0.0/16"
   cluster_version    = "1.33"

   # AWS_Basic only, until the Karpenter role is fixed (see Known gaps)
   enable_karpenter = false
   ```

   If you change the region, change `availability_zones` to match.

   Some values are fixed in code, not variables. Edit the file if you need to change them:

   | What | File |
   |---|---|
   | Cluster name `esign-terraform-dev` | `04-locals.tf` |
   | Node instance types and group sizes | `06-eks.tf` |
   | Kong PostgreSQL password | `09-helm-core.tf` |
   | Grafana admin password (AWS_HELM) | `14-helm-monitoring.tf` |
   | Jenkins admin password (AWS_HELM) | `15-helm-cicd.tf` |
   | Jenkins volume zone `ap-southeast-1a` and ClusterIssuer email (AWS_HELM) | `09-helm-core.tf` |

   Change these passwords before you apply.

5. **Init, plan, apply.** Terraform reads `terraform.tfvars` on its own.

   ```bash
   terraform init
   terraform plan -out=tfplan
   terraform apply tfplan
   ```

6. **Connect kubectl.**

   ```bash
   aws eks update-kubeconfig --name esign-terraform-dev --region ap-southeast-1
   ```

   `terraform output -raw configure_kubectl` prints the same command with your region. Only the IAM identity that ran `apply` gets cluster admin (`enable_cluster_creator_admin_permissions = true`). Add EKS access entries for anyone else.

7. **Check it.**

   ```bash
   kubectl get nodes -L nodegroup   # AWS_Basic: 3 nodes. AWS_HELM: 13 nodes.
   kubectl get pods -A
   helm list -A                     # optional
   ```

   In AWS_HELM, `terraform output service_endpoints_info` prints the commands that show the Grafana, Argo CD, Jenkins, Kong and NGINX load balancer hostnames.

8. **Tear down.** Run it from the folder you deployed.

   ```bash
   cd "Terraform AWS_HELM/environments/dev"   # or "Terraform AWS_Basic/environments/dev"
   terraform destroy
   ```

   In AWS_HELM, the Loki bucket is versioned and has no `force_destroy`. Empty it, old versions included, before `destroy`, or the bucket delete fails. The EBS volumes, EFS and the bucket have no `prevent_destroy`, so `destroy` deletes their data. Delete the state bucket and lock table yourself when you are done.

## Settings

Variables are in `03-variables.tf`. Both baselines share these:

| Variable | Default | What it does |
|---|---|---|
| `aws_region` | `ap-southeast-1` | Region for every resource. Must look like `us-east-1`. |
| `availability_zones` | `["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"]` | AZs for the subnets. Must be in `aws_region`. AWS_HELM puts its EBS volumes in the first one. |
| `vpc_cidr` | `172.20.0.0/16` | VPC range. Subnets are cut from it in `04-locals.tf`. |
| `cluster_version` | `1.33` | Kubernetes version. Allowed: 1.28 to 1.33. |
| `cluster_admin_arns` | One account-specific IAM user ARN | Not used. The access entry that would read it is commented out in `06-eks.tf`. |
| `initial_node_instance_type` | `t3.xlarge` | Not used. |
| `initial_node_disk_size` | `100` | Not used. |

Toggles. `true` installs the component and its IAM role, if it has one.

| Toggle | Default | Baseline | Installs |
|---|---|---|---|
| `enable_aws_ebs_csi_driver` | `true` | Both | EBS CSI driver |
| `enable_aws_efs_csi_driver` | `true` | Both | EFS CSI driver |
| `enable_aws_load_balancer_controller` | `true` | Both | AWS Load Balancer Controller |
| `enable_cert_manager` | `true` | Both | cert-manager |
| `enable_external_secrets` | `true` | Both | External Secrets Operator |
| `enable_metrics_server` | `true` | Both | metrics-server |
| `enable_karpenter` | `true` | Both | Karpenter |
| `enable_ingress_nginx` | `true` | Both | ingress-nginx (internal NLB) |
| `enable_kong` | `true` | Both | Kong (internet-facing NLB) |
| `enable_monitoring_stack` | `true` | AWS_HELM | kube-prometheus-stack |
| `enable_loki` | `true` | AWS_HELM | Loki and Promtail |
| `enable_jenkins` | `true` | AWS_HELM | Jenkins |
| `enable_argocd` | `true` | AWS_HELM | Argo CD |
| `enable_argocd_apps` | `false` | AWS_HELM | argocd-apps, with an empty app list |

In AWS_HELM, `esign-platform`, the EBS volumes, EFS and the Loki bucket have no toggle. They are always created.

## Cost

Rough monthly, `ap-southeast-1`.

Base dev (both options):

| Item | Rough monthly |
|---|---|
| EKS control plane | ~$74 |
| 2 × t3.medium nodes | ~$60–70 |
| EBS volumes | ~$5–10 |
| ALB/NLB | ~$20–30 + usage (LCUs/GB) |
| CloudWatch logs/metrics | ~$5–15 |
| Approx total | ~$160–220+ |

Extra if using AWS_HELM features (when enabled):

| Item | Rough monthly |
|---|---|
| EFS | ~$6–20+ (storage/throughput) |
| More controllers/ALBs/monitoring storage | variable |

These figures assume 2 × t3.medium nodes. At desired size the code runs 3 × t3.medium (AWS_Basic) or 13 × m5.xlarge (AWS_HELM). It also creates a NAT gateway, which is not in the list. Expect more, and much more for AWS_HELM. In AWS_HELM, EFS is always created. `Terraform AWS_HELM/README.md` has its own node-level estimate.

Tips: keep node groups small, disable unused add-ons, prefer Spot/Savings Plans, and tag resources.

## Folder layout

```text
Terraform_IaC/
├── README.md
├── commit_per_file.py              makes one git commit per new or changed file
├── Terraform AWS_Basic/
│   ├── .gitignore
│   ├── README.md
│   └── environments/
│       └── dev/
│           ├── 00-versions.tf      Terraform and provider versions
│           ├── 01-backend.tf       S3 state, DynamoDB lock
│           ├── 02-providers.tf     aws, kubernetes, helm providers
│           ├── 03-variables.tf     inputs and toggles
│           ├── 04-locals.tf        cluster name, subnet math, tags
│           ├── 05-vpc.tf           VPC, subnets, NAT, flow logs
│           ├── 06-eks.tf           EKS cluster, add-ons, node groups
│           ├── 07-iam-irsa.tf      IRSA roles and policies
│           ├── 08-namespaces.tf    dev, kong, monitoring, platform-tools
│           ├── 09-helm-core.tf     core Helm releases
│           └── 10-outputs.tf       outputs
└── Terraform AWS_HELM/
    ├── .gitignore
    ├── README.md
    ├── environments/
    │   └── dev/
    │       ├── 00-versions.tf … 10-outputs.tf
    │       │                       same 11 files as AWS_Basic, plus the Loki role,
    │       │                       the esign-platform release and extra outputs
    │       ├── 11-ebs-volumes.tf   6 pre-created EBS volumes
    │       ├── 12-efs.tf           EFS, mount targets, access point
    │       ├── 13-s3-loki.tf       S3 bucket for Loki
    │       ├── 14-helm-monitoring.tf
    │       │                       kube-prometheus-stack, Loki, Promtail
    │       └── 15-helm-cicd.tf     Jenkins, Argo CD, argocd-apps
    └── helm/
        └── charts/
            └── esign-platform/
                ├── Chart.yaml
                ├── values.yaml
                └── templates/
                    ├── cert-manager/clusterissuers.yaml
                    ├── external-secrets-operator/clustersecretstores.yaml
                    ├── karpenter/ec2nodeclasses.yaml
                    ├── karpenter/nodepools.yaml
                    ├── namespaces.yaml
                    ├── persistentvolumeclaims.yaml
                    ├── persistentvolumes.yaml
                    ├── secrets.yaml
                    ├── serviceaccounts.yaml
                    └── storageclasses.yaml
```

## Known gaps

- **AWS_Basic does not plan as shipped.** Its Karpenter IAM role points at a node group named `initial`. That group does not exist. Only `platform` and `application` do. Set `enable_karpenter = false`, or fix `07-iam-irsa.tf`.
- **AWS_Basic passes the string `"platform"` where Helm expects `true`.** This hits cert-manager `crds.enabled`, and Kong `ingressController.enabled` and `postgresql.enabled`. AWS_HELM uses `true`.
- **Karpenter is incomplete in both.** The chart is told to use an SQS interruption queue. AWS_HELM's EC2NodeClass uses an IAM role `KarpenterNodeRole-esign-terraform-dev` and security groups tagged `karpenter.sh/discovery`. This code creates none of them.
- **The EKS API is public.** `cluster_endpoint_public_access = true`, and no CIDR allow-list is set.
- **Broad IAM.** cert-manager may change records in every Route53 hosted zone. The External Secrets policy uses `*` for the account ID in its `dev/*` secret ARN.
- **Passwords in code.** The Kong PostgreSQL password (both) and the Grafana and Jenkins admin passwords (AWS_HELM) are plain values in `.tf` files. Argo CD runs with `server.insecure`.
- **Old or floating versions.** Kong's PostgreSQL image is `postgres` `9.5` (AWS_HELM). `kube-proxy` takes the latest add-on. Jenkins plugins use `:latest`. Karpenter nodes use `al2023@latest`.
- **Hardcoded names.** Both baselines use the same cluster name, state bucket, state key (`dev/terraform.tfstate`) and lock table. `01-backend.tf` says it uses a local backend, but it is S3. The `cluster_admin_arns` default is an account-specific ARN, and it is not used.
- **AWS_HELM storage may double up.** The 6 EBS volumes are bound to static PVs with fixed claim names. The Prometheus, Grafana, Alertmanager and Loki charts ask for their own new volumes (their `volumeName` lines are commented out). The pre-created volumes may sit unused. Only the Jenkins PV pins its zone.
- **AWS_HELM toggles are not independent.** The `esign-platform` chart always creates cert-manager, External Secrets and Karpenter objects. Turning off `enable_cert_manager`, `enable_external_secrets` or `enable_karpenter` makes that release fail.
- **One NAT gateway.** If its AZ goes down, the private subnets lose internet access.
