#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAMESPACE="notes-app"

echo "==> Creating namespace"
kubectl apply -f "${ROOT}/k8s/namespace.yaml"

echo "==> Installing local-path storage provisioner"
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.30/deploy/local-path-storage.yaml
kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' 2>/dev/null || true

echo "==> Creating ConfigMaps from application source"
kubectl create configmap backend-source \
  --namespace="${NAMESPACE}" \
  --from-file="${ROOT}/app/main.py" \
  --from-file="${ROOT}/app/auth.py" \
  --from-file="${ROOT}/app/database.py" \
  --from-file="${ROOT}/app/models.py" \
  --from-file="${ROOT}/app/schemas.py" \
  --from-file="${ROOT}/app/requirements.txt" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create configmap nginx-config \
  --namespace="${NAMESPACE}" \
  --from-file=default.conf="${ROOT}/nginx/nginx.conf" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create configmap nginx-html \
  --namespace="${NAMESPACE}" \
  --from-file="${ROOT}/nginx/html/" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "==> Deploying PostgreSQL"
kubectl apply -f "${ROOT}/k8s/postgres/"

echo "==> Deploying backend API"
kubectl apply -f "${ROOT}/k8s/backend/"

echo "==> Deploying nginx reverse proxy"
kubectl apply -f "${ROOT}/k8s/nginx/"

echo "==> Installing NGINX Ingress Controller (bare metal)"
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.12.0/deploy/static/provider/baremetal/deploy.yaml

echo "==> Waiting for ingress controller"
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=180s

echo "==> Applying Ingress resource"
if ! kubectl apply -f "${ROOT}/k8s/ingress/ingress.yaml"; then
  echo ""
  echo "WARNING: Ingress resource could not be applied (admission webhook unreachable)."
  echo "The app is still reachable via NodePort on any worker node:"
  echo "  http://<node-ip>:30080"
  echo ""
  echo "To fix ingress, ensure the API server can reach the ingress-nginx admission"
  echo "webhook service, then re-run:"
  echo "  kubectl apply -f k8s/ingress/ingress.yaml"
  echo ""
fi

echo "==> Waiting for application pods"
kubectl wait --namespace="${NAMESPACE}" \
  --for=condition=ready pod \
  --selector=app=postgres \
  --timeout=180s

kubectl wait --namespace="${NAMESPACE}" \
  --for=condition=ready pod \
  --selector=app=backend \
  --timeout=300s

kubectl wait --namespace="${NAMESPACE}" \
  --for=condition=ready pod \
  --selector=app=nginx-proxy \
  --timeout=120s

NODE_IP="$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')"
HTTP_PORT="$(kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.spec.ports[?(@.name=="http")].nodePort}' 2>/dev/null || true)"
NGINX_PORT="$(kubectl get svc -n notes-app nginx-proxy -o jsonpath='{.spec.ports[0].nodePort}')"

echo ""
echo "=============================================="
echo " Cloud Notes deployed successfully!"
echo "=============================================="
echo ""
echo " Access the app at:"
echo "   http://${NODE_IP}:${NGINX_PORT}   (nginx reverse proxy NodePort)"
if [[ -n "${HTTP_PORT}" ]]; then
  echo "   http://${NODE_IP}:${HTTP_PORT}   (via Ingress Controller, once Ingress is applied)"
fi
echo "   http://notes.local:${NGINX_PORT}  (add notes.local to /etc/hosts)"
echo ""
echo " Register a user, then log in and create notes."
echo ""
kubectl get pods,svc,ingress -n "${NAMESPACE}"
