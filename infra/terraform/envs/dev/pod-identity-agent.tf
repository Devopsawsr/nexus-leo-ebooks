# EKS Pod Identity Agent runs on eligible worker nodes and supplies
# credentials to Pods using EKS Pod Identity associations.
# Stage 2: install the agent only. EFS CSI association/add-on comes next.
resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name = aws_eks_cluster.lab.name
  addon_name   = "eks-pod-identity-agent"

  # The agent uses node IAM permissions for eks-auth:AssumeRoleForPodIdentity.
  depends_on = [aws_eks_node_group.lab]
}
