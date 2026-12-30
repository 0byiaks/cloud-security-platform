#!/usr/bin/env bash
# Tear down the lab so you stop paying.
# Run from the repo root:  ./scripts/teardown.sh

set -euo pipefail

APP_NS="app"

echo "==> 1. Remove demo apps (delete the ArgoCD Applications, which removes the apps too)"
kubectl delete -f k8s/argocd/ --ignore-not-found --wait=true --timeout=180s || true
# Leftovers from before ArgoCD, if any
helm uninstall frontend orders payments -n "$APP_NS" 2>/dev/null || true

echo "==> 2. Remove ExternalSecrets"
kubectl delete -f k8s/app/external-secrets/ --ignore-not-found || true

echo "==> 3. Remove platform tools"
helm uninstall argocd -n argocd || true
helm uninstall reloader -n reloader || true
helm uninstall external-secrets -n external-secrets || true
helm uninstall kps -n monitoring || true

echo "==> 4. Check no LoadBalancer services are left (these block terraform destroy)"
kubectl get svc -A | grep LoadBalancer || echo "    None found, good."

echo "==> 5. Terraform destroy"
terraform -chdir=infra destroy -auto-approve

echo "==> Done. Everything is gone except the S3 state bucket."