# Nexus Leo DEV - AWS Load Balancer Controller

> **Current DEV-lab authentication:** The cluster-bootstrap and ALB workflows now use the existing `aws-dev` Environment secret `AWS_TERRAFORM_ROLE_ARN`, matching the working Terraform workflow. This is a **temporary lab-only workaround** and gives Kubernetes deployment jobs a powerful infrastructure identity. The dedicated role in `github-eks-deployer.tf` is retained for the eventual least-privilege transition, but the workflows do not use it until it has been provisioned and its trust/access verified. GitHub OIDC authentication can succeed while `kubectl` still fails if this role lacks an EKS access entry; do not add broad access outside this isolated lab.


## Pinned, tested setup (December 2026)

- Chart: `eks/aws-load-balancer-controller`
- Chart **3.6.3**, app **v3.6.3** (previous README incorrectly referred to 3.8.0).
- Helm release: `aws-load-balancer-controller` in `kube-system`.
- DEV values: `values-dev.yaml`.
- `ALBGatewayAPI: true`, `replicaCount: 1`, `enableServiceMutatorWebhook: false`.
- AWS IAM and OIDC: Terraform root `infra/terraform/envs/dev`.
- ServiceAccount: Helm-created `kube-system/aws-load-balancer-controller`; IRSA role provided via annotation.

## Automate with GitHub Actions (no Argo CD)

1. Provision or verify EKS using the existing `.github/workflows/eks-infra-terraform.yml`.
2. Run manual `.github/workflows/eks-cluster-bootstrap.yml` on main to install pinned standard Gateway API CRDs, install/upgrade the controller with Helm, and verify readiness.
3. Run manual `.github/workflows/nexus-alb-deploy.yml` on main to deploy Nexus Leo in namespace `nexus-dev`, create Gateway/HTTPRoute and verify ALB listener and web response.
4. Detailed resource configuration and one-time access setup: `infra/gateway/nexus-dev/README.md`.

Both Kubernetes workflows now use the Terraform-managed role `arn:aws:iam::981625497990:role/nexus-leo-ebooks-github-eks-deployer`; the missing `AWS_EKS_DEPLOY_ROLE_ARN` secret is no longer required. **Apply the reviewed Terraform changes first** so that role and its EKS access entry exist. It is a temporary DEV bootstrap identity with EKS cluster-admin access; do not use the controller IRSA role or the Terraform provisioning role as the runner identity.

## Ownership / safety

- Terraform: AWS EKS/VPC lookups, nodes, IAM policy, role, OIDC trust.
- Helm: controller Deployment, webhook, RBAC and ServiceAccount.
- GitHub Actions + kubectl: namespace, GatewayClass, LoadBalancerConfiguration, Service IP TargetGroupConfiguration, Gateway, HTTPRoute, web Deployment and ClusterIP Service.
- AWS Load Balancer Controller: creates AWS ALB/listeners/target groups/security groups from desired Kubernetes resources.

Helm does not automatically upgrade CRDs during upgrades; manage CRD version upgrades explicitly. All new automation is **manual dispatch only**, with no unapproved ALB deployment on push.

**Do not run the new Nexus Leo Gateway workflow without checking the already existing lab Gateway in namespace `dev`: it may create a second, chargeable ALB.** For production add HTTPS/ACM, private workload networking, multi-node HA and approval controls.

The original Helm release was manually installed using chart 3.6.3; adding this automation does not re-run an installation or modify the live cluster.
