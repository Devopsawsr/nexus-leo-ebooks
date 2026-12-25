# IAM permissions for the Amazon EFS CSI controller.
# Stage 1 only: this file does not install the CSI add-on or change EKS nodes.
# EKS Pod Identity requires the eks-pod-identity-agent add-on and a Pod Identity
# association, which will be configured separately in the next stage.

data "aws_iam_policy_document" "efs_csi_pod_identity_trust" {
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

resource "aws_iam_role" "efs_csi" {
  name               = "${var.cluster_name}-efs-csi-controller"
  assume_role_policy = data.aws_iam_policy_document.efs_csi_pod_identity_trust.json
}

resource "aws_iam_role_policy_attachment" "efs_csi" {
  role       = aws_iam_role.efs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
}

output "efs_csi_role_arn" {
  description = "IAM role to associate with kube-system/efs-csi-controller-sa in the EFS CSI add-on."
  value       = aws_iam_role.efs_csi.arn
}
