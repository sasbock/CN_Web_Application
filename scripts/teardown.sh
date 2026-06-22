#!/usr/bin/env bash
set -euo pipefail

echo "==> Removing application namespace"
kubectl delete namespace notes-app --ignore-not-found

echo "==> Removing ingress controller"
kubectl delete namespace ingress-nginx --ignore-not-found

echo "Done."
