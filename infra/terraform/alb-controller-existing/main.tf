# Read-only inspection of the currently running Nexus Leo environment.
# This root intentionally declares NO resources, imports, or backend.
# It must not be combined with the EKS provisioning Terraform state.

data "aws_caller_identity" "current" {}

data "aws_eks_cluster" "existing" {
  name = var.cluster_name
}

data "aws_vpc" "existing" {
  id = var.vpc_id
}

data "aws_subnet" "alb" {
  for_each = toset(var.alb_subnet_ids)
  id       = each.value
}

data "aws_iam_openid_connect_provider" "eks" {
  url = data.aws_eks_cluster.existing.identity[0].oidc[0].issuer
}

data "aws_iam_role" "controller" {
  name = var.controller_role_name
}

data "aws_iam_policy" "controller" {
  arn = var.controller_policy_arn
}

locals {
  alb_subnet_azs = distinct([
    for subnet in data.aws_subnet.alb : subnet.availability_zone
  ])
}

output "existing_infrastructure" {
  description = "Existing infrastructure and IRSA identities; no AWS objects are created."
  value = {
    account_id            = data.aws_caller_identity.current.account_id
    cluster_name          = data.aws_eks_cluster.existing.id
    cluster_status        = data.aws_eks_cluster.existing.status
    vpc_id                = data.aws_vpc.existing.id
    alb_subnet_ids        = var.alb_subnet_ids
    alb_availability_zones = local.alb_subnet_azs
    oidc_provider_arn     = data.aws_iam_openid_connect_provider.eks.arn
    controller_role_arn   = data.aws_iam_role.controller.arn
    controller_policy_arn = data.aws_iam_policy.controller.arn
    service_account       = "kube-system/aws-load-balancer-controller"
  }

  precondition {
    condition     = data.aws_eks_cluster.existing.vpc_config[0].vpc_id == data.aws_vpc.existing.id
    error_message = "EKS is not running in the expected existing VPC."
  }

  precondition {
    condition     = alltrue([for subnet in data.aws_subnet.alb : subnet.vpc_id == data.aws_vpc.existing.id])
    error_message = "One or more ALB subnets are not in the expected VPC."
  }

  precondition {
    condition     = length(local.alb_subnet_azs) >= 2
    error_message = "ALB subnets must span at least two distinct Availability Zones."
  }

  precondition {
    condition     = data.aws_eks_cluster.existing.status == "ACTIVE"
    error_message = "EKS cluster is not ACTIVE."
  }

  precondition {
    condition     = contains(data.aws_iam_role.controller.managed_policy_arns, data.aws_iam_policy.controller.arn)
    error_message = "The expected controller IAM policy is not attached to the existing IAM role."
  }
}
