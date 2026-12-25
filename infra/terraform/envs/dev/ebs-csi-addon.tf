# EBS CSI managed add-on for EKS EC2 worker nodes.
# Reuses the Pod Identity Agent already deployed for EFS CSI.
# Installing the driver does not create any EBS PersistentVolumes or PVCs.
resource "aws_eks_addon" "ebs_csi_driver" {
  cluster_name = aws_eks_cluster.lab.name
  addon_name   = "aws-ebs-csi-driver"

  pod_identity_association {
    service_account = "ebs-csi-controller-sa"
    role_arn        = aws_iam_role.ebs_csi.arn
  }

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_iam_role_policy_attachment.ebs_csi,
  ]
}
