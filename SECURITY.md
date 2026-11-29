# Security

## Reporting a problem

Use **Report a vulnerability** on this repository's **Security** tab (GitHub private vulnerability reporting),
with what you found and how to reproduce it. Please do not open a public issue for anything exploitable.

## What this code is trusted with

It creates an EKS cluster, its VPC and the IAM roles its add-ons use, in one AWS account. Whoever runs
`terraform apply` needs broad AWS rights; the code then gives each add-on a smaller role of its own.

There are two baselines. `Terraform AWS_Basic` is the cluster and core add-ons. `Terraform AWS_HELM` adds
storage, monitoring, Jenkins and Argo CD. File names below are under `environments/dev/` in both, unless
marked (HELM).

## What is enforced, and where

| Control | Where |
|---|---|
| Nodes and the control plane's network interfaces sit in private subnets | `05-vpc.tf`, `06-eks.tf` |
| VPC flow logs go to CloudWatch and are kept 7 days | `05-vpc.tf` |
| Nodes need IMDSv2 tokens (hop limit 2) and do not expose instance tags in metadata | `06-eks.tf` `metadata_options` |
| Node root volumes are encrypted | `06-eks.tf` `block_device_mappings` |
| Each add-on gets its own IAM role through IRSA, bound to one namespace and service account | `07-iam-irsa.tf` |
| External Secrets can only read secrets named `dev/*` in the cluster's region | `07-iam-irsa.tf` `external_secrets_policy` |
| Loki can reach only its own bucket (HELM) | `07-iam-irsa.tf` `loki_s3` |
| Terraform state is kept in S3 with encryption on and a DynamoDB lock | `01-backend.tf` |
| Ingress NGINX, Jenkins, Grafana and Argo CD get internal load balancers (HELM) | `09-helm-core.tf`, `14-helm-monitoring.tf`, `15-helm-cicd.tf` |
| EBS volumes, the EFS file system and the storage classes are encrypted (HELM) | `11-ebs-volumes.tf`, `12-efs.tf`, `09-helm-core.tf` |
| EFS accepts NFS only from the cluster's node security group (HELM) | `12-efs.tf` |
| The Loki bucket blocks public access, is versioned and encrypted, and expires logs after 90 days (HELM) | `13-s3-loki.tf` |
| Helm chart versions and most EKS add-on versions are pinned exactly | `09-helm-core.tf`, `06-eks.tf` |
| Region, VPC CIDR and Kubernetes version are validated before anything is planned | `03-variables.tf` |
| The cluster CA output is marked sensitive | `10-outputs.tf` |
| State, `*.tfvars`, plan files and kubeconfig stay out of Git | each baseline's `.gitignore` |

## What is checked on every change

Nothing yet. There is no CI workflow: no `terraform validate`, no tfsec, Checkov or Trivy, no gitleaks.

## What is not covered yet

- Default admin passwords for Jenkins, Grafana and Kong's Postgres are written in the code (HELM; Kong's in
  both). They also end up in Terraform state and Helm release secrets. Replace them with External Secrets or
  generated values before any apply.
- The EKS API endpoint is public with no allowed CIDR list (`06-eks.tf`). A valid AWS login is still required.
- Cert-manager's role can change records in every Route 53 hosted zone in the account, not one zone
  (`07-iam-irsa.tf`).
- Kong's Postgres runs an end-of-life image (HELM `09-helm-core.tf`).
- Argo CD serves plain HTTP (`server.insecure`) and Loki runs without auth (HELM).
- Kong's proxy gets an internet-facing load balancer with no WAF, TLS policy or source allow-list in code.
- In `Terraform AWS_Basic`, the ingress-nginx load balancer settings are set under `service.*`, but the chart
  reads `controller.service.*`, so the internal scheme does not apply as written.
- The External Secrets store is cluster-wide, so any namespace that can create an `ExternalSecret` can read
  every `dev/*` secret (HELM `09-helm-core.tf`).
- No NetworkPolicies and no Pod Security Standards labels on the namespaces (`08-namespaces.tf`).
- Cluster access rests on `enable_cluster_creator_admin_permissions`. The explicit access entries are commented
  out, and `cluster_admin_arns` is not used.
- A default in `03-variables.tf` holds an account-specific IAM ARN. Move it to a `tfvars` file.
- Secrets encryption, control plane logging and the endpoint's network rules are not set here; the EKS module's
  defaults apply.
- The state bucket and lock table are created outside this code, so their versioning, public access block and
  access policy are not checked here. Both baselines use the same state key, so one apply can overwrite the
  other's state.
- `.terraform.lock.hcl` is ignored, so provider checksums are not pinned. Modules use `~>` ranges, `kube-proxy`
  uses `most_recent`, and Karpenter nodes use the `al2023@latest` image.
- `prevent_destroy` is commented out on the EBS volumes, EFS and the Loki bucket.
