# Nexus Leo - automated DEV ALB and frontend

These are **new** production-style practice manifests, not a modification of the legacy `infra/k8s/overlays/dev` files that use the different namespace `nexus-leo`.

## Ownership and order

- Existing `.github/workflows/eks-infra-terraform.yml`: creates EKS, VPC lookup, node group, IAM, OIDC, controller role/policy.
- `.github/workflows/eks-cluster-bootstrap.yml`: **manually triggered**, installs standard Gateway API CRDs v1.6.0, Helm AWS Load Balancer Controller **chart 3.6.3** and validates its CRDs.
- `.github/workflows/nexus-alb-deploy.yml`: **manually triggered**, applies namespace, GatewayClass, Nexus Leo web Deployment/ClusterIP Service, AWS LoadBalancerConfiguration, **service-specific IP TargetGroupConfiguration**, Gateway and HTTPRoute; validates controller reconciliation, AWS HTTP listener and an HTTP response.

## One-time GitHub/AWS access setup

Both workflows use the already existing **GitHub Environment `aws-dev`**, GitHub OIDC and a GitHub Environment secret named **`AWS_EKS_DEPLOY_ROLE_ARN`**. Add the ARN of a deployment IAM role that:

1. Has a GitHub OIDC trust restricted to the intended repository/environment (not long-lived AWS keys).
2. Has AWS permissions for EKS `DescribeCluster`, IAM `GetRole` (bootstrap), ELBv2 `DescribeLoadBalancers`/`DescribeListeners` (verification), STS `GetCallerIdentity` and relevant describe operations.
3. Is granted **Kubernetes authorization** via an EKS access entry and appropriate cluster-scoped RBAC (or a reviewed cluster-admin EKS access policy for a temporary lab bootstrap). **AWS authentication alone does not authorize `kubectl`.** The cluster-bootstrap job needs cluster-level rights for CRDs, RBAC and `kube-system`; scope the app deploy role down separately before production.

Do not assume the existing Terraform CI role is an EKS Kubernetes administrator, and do not grant the controller ServiceAccount IAM role to GitHub Actions.

The role's AWS permissions are distinct from the controller's IRSA role and should be provisioned and reviewed separately.

## First manual run

1. Ensure Terraform has completed and the EKS node is Ready; verify the deployment role's access entry and GitHub Environment secret.
2. Run **Nexus Leo - EKS Cluster Bootstrap** on `main`.
3. Run **Nexus Leo - ALB Gateway and Web Deployment** on `main`.
4. Inspect job results and the current Gateway DNS. An ALB incurs AWS charges while running.

These workflows are **not** automatically triggered by a push, to avoid unexpectedly creating chargeable ALBs. They use HTTP port 80 for the lab; production requires HTTPS/ACM and hardened networking.

## Frontend Deployment and selector validation

The Nexus Leo frontend Deployment is `nexus-web-deploy` in `nexus-dev`, with 1 replica, revision history limit 10, ECR image `web-sha-f066ead31ba2-49185626004-1`, readiness probe and resource requests/limits. The ClusterIP Service is named `nexus-web`.

Before applying any Kubernetes resources, the ALB workflow runs:

```bash
python3 -m pip install PyYAML==6.0.3
python3 scripts/validate-nexus-gateway-labels.py
```

The validator **fails the GitHub Actions job** if the Deployment selector, Pod template labels or Service selector are missing, empty, or mismatched. It also checks the requested Deployment name, namespace, ClusterIP Service and container/Service port mapping. Expected matching selector for all resources: `app: nexus-web`.

For a deliberate negative test, remove `spec.selector.matchLabels` on a local branch and run the validator: it should print an `::error::` message and exit nonzero. Restore it before committing.

When adopting these manifests in a cluster where a differently named Deployment already exists, Kubernetes will **create a new Deployment** rather than rename the old one. Confirm and clean up obsolete resources separately after verifying the new deployment; do not blindly delete live workloads.

## Local verification

```bash
kubectl get gatewayclass nexus-alb
kubectl get deploy,pods,svc,endpointslices,gateway,httproute -n nexus-dev\nkubectl rollout status deployment/nexus-web-deploy -n nexus-dev
kubectl get targetgroupconfiguration -n nexus-dev
kubectl get gateway nexus-gateway -n nexus-dev -o jsonpath='{.status.addresses[0].value}{"\n"}'
kubectl logs -n kube-system deployment/aws-load-balancer-controller --tail=100
```

## Important Nexus Leo troubleshooting lesson

We reproduced `TargetGroup port is empty. When using Instance targets, your service must be of type NodePort or LoadBalancer` because a ClusterIP Service is not compatible with **instance** targets. The new `05-targetgroupconfig.yaml` sets `targetType: ip` before applying the route, so the ALB registers Pod IPs directly.

## Existing resources / cost warning

The manual test used namespace `dev` and already created an internet-facing ALB. This new workflow deliberately uses `nexus-dev` as requested. **Running it while the older `dev` Gateway exists may create a second billable ALB.** Review/retire old resources safely before deploying the new namespace. Do not delete them blindly.

The current DEV Helm values are pinned to chart 3.6.3; existing CRDs are installed on initial Helm installation, but future upgrades of CRDs need an explicit migration plan.
