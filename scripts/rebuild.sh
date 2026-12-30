#!/usr/bin/env bash
# Rebuild the Cloud Security Platform lab from scratch.
# Run from the repo root:  ./scripts/rebuild.sh
# Stops on the first error (set -e), so you see exactly which step failed.

set -euo pipefail

# ---- Settings: change these if your names differ ----
REGION="eu-west-2"
CLUSTER="csp-lab-eks"
APP_NS="app"

START=$(date -u +%s)
echo "Rebuild started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# ---- 1. Infrastructure ----
echo "==> 1. Terraform apply"
terraform -chdir=infra apply -auto-approve

echo "==> Connecting kubectl to the cluster"
aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION"
kubectl get nodes

# ---- 2. Namespaces (apply = no error if they already exist) ----
echo "==> 2. Namespaces"
for ns in monitoring external-secrets reloader "$APP_NS"; do
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
done

# ---- 3. Secrets ----
echo "==> 3a. Grafana admin secret (only created if missing)"
kubectl get secret grafana-admin -n monitoring >/dev/null 2>&1 || \
  kubectl create secret generic grafana-admin -n monitoring \
    --from-literal=admin-user=admin \
    --from-literal=admin-password="$(openssl rand -base64 24)"

echo "==> 3b. Initial values in AWS Secrets Manager"
for svc in orders payments; do
  aws secretsmanager put-secret-value --region "$REGION" \
    --secret-id "csp/lab/$svc/db-password" \
    --secret-string "$(openssl rand -base64 24)" >/dev/null
done

# ---- 4. Helm repos ----
echo "==> 4. Helm repos"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add external-secrets https://charts.external-secrets.io >/dev/null 2>&1 || true
helm repo add stakater https://stakater.github.io/stakater-charts >/dev/null 2>&1 || true
helm repo add podinfo https://stefanprodan.github.io/podinfo >/dev/null 2>&1 || true
helm repo update

# ---- 5. Platform (order matters) ----
# --wait = don't move on until the pods are ready
echo "==> 5a. Monitoring"
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  -n monitoring -f k8s/platform/monitoring.yaml --wait --timeout 10m

echo "==> 5a+. Grafana dashboards (loaded by the Grafana sidecar from labelled ConfigMaps)"
for f in k8s/dashboards/*.json; do
  name="dashboard-$(basename "$f" .json)"
  kubectl create configmap "$name" -n monitoring --from-file="$f" \
    --dry-run=client -o yaml | kubectl apply -f -
  kubectl label configmap "$name" -n monitoring grafana_dashboard=1 --overwrite
done

echo "==> 5b. External Secrets Operator"
helm upgrade --install external-secrets external-secrets/external-secrets \
  -n external-secrets -f k8s/platform/eso-values.yaml --wait

echo "==> 5c. Reloader"
helm upgrade --install reloader stakater/reloader \
  -n reloader -f k8s/platform/reloader-values.yaml --wait

echo "==> 5d. ArgoCD"
ARGOCD_VALUES=()
[ -f k8s/platform/argocd-values.yaml ] && ARGOCD_VALUES=(-f k8s/platform/argocd-values.yaml)
helm upgrade --install argocd argo/argo-cd -n argocd "${ARGOCD_VALUES[@]}" --wait --timeout 10m

# ---- 6. Pull secrets from AWS into the cluster ----
echo "==> 6. ClusterSecretStore + ExternalSecrets"
kubectl apply -f k8s/app/external-secrets.yaml

echo "    Waiting for secrets to sync from AWS..."
kubectl wait --for=condition=Ready externalsecret --all -n "$APP_NS" --timeout=120s

# ---- 7. Hand the apps to ArgoCD ----
echo "==> 7. ArgoCD Applications"
kubectl apply -f k8s/argocd/

echo "    Waiting for ArgoCD to sync the apps and report them Healthy..."
for app in "${APPS[@]}"; do
  kubectl wait application "$app" -n argocd \
    --for=jsonpath='{.status.health.status}'=Healthy --timeout=600s
done


# ---- 8. Summary ----
END=$(date -u +%s)
echo
echo "==> Done. Rebuild took $(( (END - START) / 60 )) min $(( (END - START) % 60 )) s"
echo "    Record this in docs/results.md"
echo
kubectl get pods -n "$APP_NS"
kubectl get externalsecret -n "$APP_NS"
