# Nexus Leo DEV — AWS Load Balancer Controller Helm values

This directory contains **Git-tracked DEV configuration only**. No controller
has been installed by committing these files.

- Chart repository: `https://aws.github.io/eks-charts`
- Chart name: `aws-load-balancer-controller`
- Pinned chart version: **3.8.0**
- Target namespace: `kube-system`
- Helm release name: `aws-load-balancer-controller`
- Values file: `values-dev.yaml`

## Ownership boundaries

- **Terraform**: existing VPC/EKS and cluster OIDC provider, IAM role,
  controller IAM policy and their attachment under
  `infra/terraform/envs/dev`.
- **Helm**: Kubernetes controller Deployment/RBAC/webhooks and its
  `kube-system/aws-load-balancer-controller` ServiceAccount, annotated
  with the Terraform-created IAM role ARN.
- **Application manifests**: GatewayClass, Gateway, HTTPRoute, target
  group configuration and frontend/backend Kubernetes resources.

`serviceAccount.create: true` is appropriate here because the previous
EKS cluster was deleted. **Check the ServiceAccount does not already exist
before deploying**, and don't switch ownership of an existing account.

## Why these values?

- `clusterName`: the actual DEV EKS cluster.
- `region`/`vpcId`: explicit AWS discovery settings; no worker-node IMDS
  discovery dependency.
- `serviceAccount.annotations.eks.amazonaws.com/role-arn`: requests IRSA
  credentials for this Kubernetes identity only.
- `controllerConfig.featureGates.A LBGatewayAPI` (written without the
  space as `ALBGatewayAPI` in YAML): enables the ALB Gateway API controller
  in the pinned chart.
- `replicaCount: 1`: dev lab has a single worker; not a production HA setting.

## Before installation (not performed yet)

1. Verify Terraform IAM policy and role are compatible with chart/controller
   version 3.8.0, and role trust OIDC issuer equals the current EKS issuer.
2. Install/pin the **standard Gateway API CRDs** and AWS **controller-specific
   Gateway CRDs**, using the compatible controller documentation.
3. Check for any existing controller Helm release, Deployment and ServiceAccount
   so we do not accidentally create duplicate ownership.
4. Review chart defaults and render templates with the DEV values before install.
5. Install with an approved, pinned chart; verify controller rollout, IRSA
   association and logs before creating Gateway resources.

We will design the Helm installation automation later, separately from this
configuration-only commit. **No `helm install` or `terraform apply` is
performed by this change.**

Useful source: https://github.com/aws/eks-charts/tree/master/stable/aws-load-balancer-controller
