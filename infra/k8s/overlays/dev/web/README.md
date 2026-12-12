# Dev Web deployment

Both Dev overlay entry points render the same Web-only resources in `nexus-leo`.

```bash
kubectl kustomize infra/k8s/overlays/dev
make deploy-web-dev CONFIRM_DEPLOY_WEB=YES
kubectl rollout status deployment/nexus-dev-deploy -n nexus-leo
kubectl get deploy,rs,pods,svc -n nexus-leo
kubectl port-forward -n nexus-leo svc/web 8080:80
```

Check cluster context, ECR image availability and capacity for six non-terminating Pods during rollout before deploying. The old namespace is not deleted automatically. The Web Service remains ClusterIP; backend APIs are not deployed by this overlay.
