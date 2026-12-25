# EFS CSI add-on uses the EKS Pod Identity Agent installed previously.
# It installs the EFS CSI controller and node DaemonSet.
resource "aws_eks_addon" "efs_csi_driver" {
  cluster_name = aws_eks_cluster.lab.name
  addon_name   = "aws-efs-csi-driver"

  pod_identity_association {
    service_account = "efs-csi-controller-sa"
    role_arn        = aws_iam_role.efs_csi.arn
  }

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_iam_role_policy_attachment.efs_csi,
  ]
}
