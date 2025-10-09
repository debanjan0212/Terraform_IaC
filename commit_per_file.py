import os, subprocess, sys

def run(cmd):
    subprocess.check_call(cmd, stdout=sys.stdout, stderr=sys.stderr)

def commit_message(path):
    base = os.path.basename(path)
    mapping = {
        "00-versions.tf":"Add Terraform required versions",
        "01-backend.tf":"Add remote backend configuration",
        "02-providers.tf":"Add AWS provider configuration",
        "03-variables.tf":"Add input variables for VPC and EKS",
        "04-locals.tf":"Add locals for naming and tags",
        "05-vpc.tf":"Add VPC, subnets and routing",
        "06-eks.tf":"Add EKS cluster and node groups",
        "07-iam-irsa.tf":"Add IAM roles for service accounts (IRSA)",
        "08-namespaces.tf":"Add Kubernetes namespaces",
        "09-helm-core.tf":"Install core add-ons with Helm",
        "10-outputs.tf":"Add Terraform outputs",
        "11-ebs-volumes.tf":"Add EBS volumes and storage classes",
        "12-efs.tf":"Add EFS filesystem and mounts",
        "13-s3-loki.tf":"Add S3 bucket for Loki object storage",
        "14-helm-monitoring.tf":"Add monitoring stack (Loki, Grafana, Tempo)",
        "15-helm-cicd.tf":"Add CI/CD tooling (ArgoCD/GitOps)",
        "Chart.yaml":"Add Helm chart metadata",
        "values.yaml":"Add Helm default values",
    }
    if base in mapping:
        return mapping[base]
    if base == "README.md":
        return "Add README for AWS_Basic baseline" if path.startswith("Terraform AWS_Basic/") else "Add README for AWS_HELM baseline"
    if base.endswith((".yaml",".yml")):
        if "/templates/cert-manager/" in path:                return "Add cert-manager manifests"
        if "/templates/external-secrets-operator/" in path:   return "Add External Secrets Operator manifests"
        if "/templates/karpenter/" in path:                   return "Add Karpenter manifests"
        if path.endswith("/templates/namespaces.yaml") or base == "namespaces.yaml": return "Add Kubernetes namespaces"
        if base == "storageclasses.yaml":                     return "Add StorageClasses"
        if base == "serviceaccounts.yaml":                    return "Add service accounts"
        if base == "secrets.yaml":                            return "Add Kubernetes secrets templates"
        if base == "persistentvolumes.yaml":                  return "Add PersistentVolumes"
        if base == "persistentvolumeclaims.yaml":             return "Add PersistentVolumeClaims"
        return f"Add Helm/Kubernetes manifest: {base}"
    if base.endswith(".tf"):
        return f"Add Terraform configuration: {base}"
    if path.startswith("Terraform AWS_Basic/"):
        return f"Add AWS_Basic file: {base}"
    if path.startswith("Terraform AWS_HELM/"):
        return f"Add AWS_HELM file: {base}"
    return f"Add {path}"

# Untracked or modified files under the two folders, excluding ignored files
out = subprocess.check_output([
    "git","ls-files","--others","--modified","--exclude-standard",
    "--","Terraform AWS_Basic","Terraform AWS_HELM"
], text=True)
files = [l for l in out.splitlines() if l.strip()]

if not files:
    print("Nothing to commit.")
    sys.exit(0)

for f in files:
    run(["git","add",f])
    run(["git","commit","-m",commit_message(f)])

print("Done.")
