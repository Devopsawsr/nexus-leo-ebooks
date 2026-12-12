# Nexus Leo — Dev Web deployment

The **Dev-specific Deployment file** is now [../deployment.yaml](../deployment.yaml); its Service is [../service.yaml](../service.yaml). Both Dev Kustomize entry points render those files together with the namespace, ConfigMap and shared ServiceAccount. No circular Kustomize reference remains.

The shared `infra/k8s/base/web/deployment.yaml` remains unchanged for QA, Staging and Production. It therefore still displays the old `web` resource and `cloudops` labels; that is intentional for environment isolation.

## Preview without changing the cluster

```bash
kubectl kustomize infra/k8s/overlays/dev
kubectl kustomize infra/k8s/overlays/dev/web
```

## Deploy only after checking your EKS context, ECR image and node capacity

```bash
make bootstrap-dev
make deploy-web-dev CONFIRM_DEPLOY_WEB=YES
kubectl rollout status deployment/nexus-dev-deploy -n nexus-leo
kubectl get deployment,rs,pods,svc -n nexus-leo
kubectl port-forward -n nexus-leo svc/web 8080:80
```

The Dev Deployment has 4 desired replicas, `maxSurge: 2`, and `maxUnavailable: 1`; up to 6 non-terminating Pods can exist during a rollout. Editing GitHub files does **not** deploy to EKS or delete resources in an older namespace.
