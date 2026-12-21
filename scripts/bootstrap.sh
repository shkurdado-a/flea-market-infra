#!/usr/bin/env bash
# Turns an empty cluster into the full production setup.
# Everything else comes from git through Argo CD.
#
# Usage: KUBECONFIG=terraform/local/kubeconfig scripts/bootstrap.sh
set -euo pipefail

cd "$(dirname "$0")/.."

AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
ARGOCD_CHART_VERSION=10.20.12

if [ ! -f "$AGE_KEY_FILE" ]; then
  echo "age key not found: $AGE_KEY_FILE" >&2
  exit 1
fi

echo "==> Cluster: $(kubectl config current-context)"

# 1. The one secret that cannot live in git: the key that decrypts the others
kubectl create namespace sops --dry-run=client -o yaml | kubectl apply -f -
kubectl -n sops create secret generic sops-age-key \
  --from-file=key="$AGE_KEY_FILE" --dry-run=client -o yaml | kubectl apply -f -

# 2. Argo CD
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null
helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
  --version "$ARGOCD_CHART_VERSION" -f platform/argocd/values.yaml --wait

# 3. Hand the cluster over to git
kubectl apply -f argocd/root.yaml

echo "==> Done. Watch: kubectl -n argocd get applications -w"
