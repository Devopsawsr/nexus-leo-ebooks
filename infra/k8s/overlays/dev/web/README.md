# Deprecated Dev Web subdirectory

Use the single supported, Web-only Dev Kustomize entry point:

```bash
kubectl kustomize infra/k8s/overlays/dev
make bootstrap-dev
make deploy-web-dev CONFIRM_DEPLOY_WEB=YES
kubectl rollout status deployment/nexus-dev-deploy -n nexus-leo
```

The actual Dev Deployment and Service are located at:
- [../deployment.yaml](../deployment.yaml)
- [../service.yaml](../service.yaml)

Do **not** use `kubectl kustomize infra/k8s/overlays/dev/web`. The nested kustomization was removed because Kustomize disallows referencing individual YAML resources outside that root. The shared `infra/k8s/base/web/deployment.yaml` is left unchanged for QA, Staging and Production.
