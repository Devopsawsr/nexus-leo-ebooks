# IAM role for the EBS CSI controller using the existing EKS Pod Identity Agent.
# Separate from the EFS CSI controller role.
data "aws_iam_policy_document" "ebs_csi_pod_identity_trust" {
  statement {
    sid     = "AllowEKSPodIdentity"
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ebs_csi" {
  name               = "${var.cluster_name}-ebs-csi-controller"
  assume_role_policy = data.aws_iam_policy_document.ebs_csi_pod_identity_trust.json
}

# AWS-managed baseline policy for EBS CSI dynamic provisioning in the DEV lab.
# Review tag-scoped alternatives (AmazonEBSCSIDriverPolicyV2 or
# AmazonEBSCSIDriverEKSClusterScopedPolicy) before production deployment.
resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

output "ebs_csi_role_arn" {
  description = "IAM role associated with kube-system/ebs-csi-controller-sa by the EBS CSI add-on."
  value       = aws_iam_role.ebs_csi.arn
}
