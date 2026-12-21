# Nexus Leo DEV LAB ONLY: dedicated GitHub Actions deployment identity.
# Avoids giving Kubernetes access to the separate Terraform provisioning role.
# The IAM principal is confined to the aws-dev GitHub environment in this repo.
# Apply through the existing Terraform infrastructure workflow before running
# EKS bootstrap or Gateway deployment.

data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "github_eks_deploy_trust" {
  statement {
    sid     = "GitHubActionsAwsDevOnly"
    actions = ["sts:AssumeRoleWithWebIdentity"]
    effect  = "Allow"

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github_actions.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:Devopsawsr/nexus-leo-ebooks:environment:aws-dev"]
    }
  }
}

resource "aws_iam_role" "github_eks_deploy" {
  name               = "${var.cluster_name}-github-eks-deployer"
  description        = "Nexus Leo DEV GitHub Actions cluster bootstrap and Gateway deploy identity"
  assume_role_policy = data.aws_iam_policy_document.github_eks_deploy_trust.json

  # GitHub workflow identity must never have the controller AWS permissions;
  # those are separately scoped to the ALB controller IRSA role.
}

data "aws_iam_policy_document" "github_eks_deploy_reads" {
  statement {
    sid       = "DescribeNexusLeoEKS"
    effect    = "Allow"
    actions   = ["eks:DescribeCluster"]
    resources = [aws_eks_cluster.lab.arn]
  }

  statement {
    sid       = "ReadControllerRole"
    effect    = "Allow"
    actions   = ["iam:GetRole"]
    resources = [aws_iam_role.lbc.arn]
  }

  statement {
    sid       = "ReadAlbStatus"
    effect    = "Allow"
    actions   = ["elasticloadbalancing:DescribeLoadBalancers", "elasticloadbalancing:DescribeListeners", "elasticloadbalancing:DescribeTargetGroups", "elasticloadbalancing:DescribeTargetHealth"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_eks_deploy_reads" {
  name   = "nexus-leo-dev-bootstrap-and-alb-read"
  role   = aws_iam_role.github_eks_deploy.id
  policy = data.aws_iam_policy_document.github_eks_deploy_reads.json
}

# TEMPORARY DEV LAB ONLY: the bootstrap workflow must install cluster-wide
# CRDs, RBAC and controllers; associate cluster-admin access with this *specific*
# GitHub principal only. Review a reduced permission model before real prod.
resource "aws_eks_access_entry" "github_eks_deploy" {
  cluster_name  = aws_eks_cluster.lab.name
  principal_arn = aws_iam_role.github_eks_deploy.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "github_eks_deploy" {
  cluster_name  = aws_eks_cluster.lab.name
  principal_arn = aws_eks_access_entry.github_eks_deploy.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

output "github_eks_deploy_role_arn" {
  description = "Role used by Nexus Leo DEV bootstrap and Gateway GitHub Actions workflows"
  value       = aws_iam_role.github_eks_deploy.arn
}
