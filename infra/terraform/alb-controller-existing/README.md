# Nexus Leo — inspect existing ALB controller prerequisites

This **read-only Terraform root** inspects the resources already used by the running
`nexus-leo-ebooks` EKS cluster and ALB Gateway API controller.

Why separate from `infra/terraform/envs/dev`? That root provisions EKS and
defines a *different* Terraform-managed controller IAM role/policy. The currently
working controller ServiceAccount uses the separately created
`NexusLeoAWSLoadBalancerControllerRole` and
`AWSLoadBalancerControllerIAMPolicy`. Blindly applying the EKS root could create
a duplicate identity or cause drift. Do not import or replace existing AWS
objects without reconciling the remote Terraform state and resource ownership.

## What it checks

- Existing EKS cluster is ACTIVE and belongs to the expected VPC.
- Two specified ALB subnets belong to that VPC and span different AZs.
- The EKS OIDC provider exists.
- The already-created IAM role and policy exist. Verify attachment separately using AWS CLI.

It does **not** provision a VPC, EKS cluster, IAM resources, Kubernetes ServiceAccount,
Helm release, Gateway or ALB. Its only declarations are data sources and an output.

## Run locally (no AWS changes)

```bash
cd infra/terraform/alb-controller-existing
terraform fmt -check
terraform init -backend=false
terraform validate
terraform plan -no-color
```

Use an AWS profile authorized to describe EKS, EC2, IAM and STS resources.
If needed, override default input values with `-var` or a `.tfvars` file.
A healthy plan should show no infrastructure changes and display the
`existing_infrastructure` output. A failed lookup or precondition means stop
and diagnose; do not run `terraform apply` as a workaround.

Check the role's attached policies (read-only):

```bash
aws iam list-attached-role-policies \\
  --role-name NexusLeoAWSLoadBalancerControllerRole \\
  --query 'AttachedPolicies[].PolicyArn' --output table
```

The result should include
`arn:aws:iam::981625497990:policy/AWSLoadBalancerControllerIAMPolicy`.

## Next, cluster bootstrap (separate Helm/GitOps ownership)

After reviewing the AWS prerequisites, install/maintain standard Gateway API CRDs,
AWS-specific Gateway CRDs and the AWS Load Balancer Controller using pinned versions.
The current cluster already has them installed. Its Helm chart is configured with
`serviceAccount.create=false`, referencing the existing IRSA ServiceAccount.
**Do not turn this flag on for the existing deployment**: that could conflict
with the current ServiceAccount owner.

For a *new* cluster, decide Terraform-versus-Helm IAM/ServiceAccount ownership
in advance; never have both tools claim the same resource. This read-only root
is not a substitute for that bootstrap.
