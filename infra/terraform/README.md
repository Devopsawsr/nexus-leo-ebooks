# Nexus Leo - AWS EKS Infrastructure (Terraform)

> **Current DEV-lab authentication:** The cluster-bootstrap and ALB workflows now use the existing `aws-dev` Environment secret `AWS_TERRAFORM_ROLE_ARN`, matching the working Terraform workflow. This is a **temporary lab-only workaround** and gives Kubernetes deployment jobs a powerful infrastructure identity. The dedicated role in `github-eks-deployer.tf` is retained for the eventual least-privilege transition, but the workflows do not use it until it has been provisioned and its trust/access verified. GitHub OIDC authentication can succeed while `kubectl` still fails if this role lacks an EKS access entry; do not add broad access outside this isolated lab.


This is the **DEV learning infrastructure** for `nexus-leo-ebooks` in `us-east-1`. Terraform creates and manages EKS infrastructure; GitHub Actions + Helm and `kubectl` bootstrap the Gateway API controller and deploy the app.

## One Terraform root for DEV

```text
infra/
  terraform/
    envs/
      dev/
        main.tf                          # existing VPC/subnet discovery; EKS and nodes
        aws-load-balancer-controller-irsa.tf  # controller IAM policy, role, OIDC
        eks-access.tf                    # EKS access entries for lab operators
        variables.tf
        outputs.tf
        ...
  helm/aws-load-balancer-controller/values-dev.yaml
  gateway/nexus-dev/
```

The separate `alb-controller-existing` Terraform root was a temporary read-only investigation tool. It has been retired. The actual Terraform root already discovers and reuses the **default VPC** and appropriate subnets in **us-east-1a/1b**, and manages the current cluster IAM resources. No AWS or Terraform state migration was needed to retire the diagnostic-only directory.

The replacement **read-only** prerequisite audit is:

```bash
bash scripts/verify-nexus-eks-prerequisites.sh
```

It verifies that EKS is ACTIVE, the cluster VPC is the expected default VPC, cluster subnets are in that VPC and span at least two AZs, and that the controller IAM role, OIDC trust and attached IAM policy are correct. It performs AWS reads only. This audit is also run after a successful Terraform Apply in the existing GitHub Actions workflow.

## Current environment

- Cluster: `nexus-leo-ebooks`, Kubernetes `1.34`
- Region: `us-east-1`, default VPC reused
- Managed node group: `nexus-leo-ebooks-node`; one On-Demand `t3.small` (min 1, max 2)
- EKS Auto Mode: **disabled**; uses an ordinary managed node group
- Gateway API and ALB: installed and operated by **separate** GitHub Actions workflows; Terraform does not create the ALB itself
- Temporary lab public-subnet/networking architecture; not production hardened

## Prerequisites (one-time)

1. Terraform state is stored in S3 bucket `reddy-buddu`, key `cloudops/eks-lab/dev/terraform.tfstate`. Retain S3 encryption, versioning, block public access, and S3 lockfile permissions.
2. GitHub Actions environment `aws-dev` supplies OIDC secret `AWS_TERRAFORM_ROLE_ARN`, a role authorized for Terraform infrastructure lifecycle and remote state.
3. The bootstrap and ALB deployment workflows use a dedicated Terraform-managed OIDC IAM role: `arn:aws:iam::981625497990:role/nexus-leo-ebooks-github-eks-deployer`. Its trust is restricted to this repository's `aws-dev` GitHub Environment, and Terraform provisions its EKS access entry. No `AWS_EKS_DEPLOY_ROLE_ARN` secret is required. The role's cluster-admin access is for this temporary DEV bootstrap lab only; reduce it for production.
4. Do not delete/recreate EKS to resolve state conflicts: reconcile verified Terraform ownership and state first.

## Resolve missing ALB deployment credentials

The earlier ALB job failed because `AWS_EKS_DEPLOY_ROLE_ARN` was unset. We now manage the role through `envs/dev/github-eks-deployer.tf`, and the bootstrap/ALB workflows reference its fixed ARN. Before running them, execute the **existing Terraform infrastructure workflow** with `plan`, review the IAM role and EKS access entry changes, and use `apply` only after confirming no unintended infrastructure changes. The OIDC provider for GitHub must already exist (the Terraform workflow uses it). Do not rerun the previous failed job against its old commit; use a fresh manual run on `main`.

## GitHub Actions workflow order

1. [EKS Infra - Terraform](../../.github/workflows/eks-infra-terraform.yml) — choose `plan`, `apply`, `recover`, or `destroy` manually. QA/staging/production are explicitly not provisioned by the current workflow.
2. [Nexus Leo - EKS Cluster Bootstrap](../../.github/workflows/eks-cluster-bootstrap.yml) — manual CRD and AWS Load Balancer Controller Helm setup.
3. [Nexus Leo - ALB Gateway and Web Deployment](../../.github/workflows/nexus-alb-deploy.yml) — manual `nexus-dev` namespace, Deployment `nexus-web-deploy`, ClusterIP Service `nexus-web`, Gateway and route creation, with target type `ip` and HTTP verification.

For browser-friendly workflow links see `.github/workflows/` in the repository root.

## Local CLI (uses the same remote state)

```bash
cd infra/terraform/envs/dev

terraform init \
  -backend-config="bucket=reddy-buddu" \
  -backend-config="key=cloudops/eks-lab/dev/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="encrypt=true" \
  -backend-config="use_lockfile=true"

terraform fmt -check
terraform validate
terraform plan
```

Run the prerequisite audit from the repository root **after EKS exists**:

```bash
cd ../../../..
bash scripts/verify-nexus-eks-prerequisites.sh
```

`terraform apply` is deliberate: it can create/update billable EKS and EC2 resources. Do not apply a plan that proposes unexpected replacement, duplicate IAM resources, or destroys.

**Security/cost:** This development lab currently uses a public EKS API endpoint, public subnet nodes and a single worker; do not treat it as production security or availability guidance. EKS, EC2 and ALBs are billable. When cleaning up, check ALBs and other controller-created AWS resources as well as Terraform-managed infrastructure.
