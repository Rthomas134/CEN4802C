#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# deploy.sh -- rolling deployment of a CI-built image to Kubernetes.
#
# Usage:  scripts/deploy.sh <tag>        e.g. scripts/deploy.sh a1b2c3d
#
# <tag> is the short commit SHA that CI published to
# ghcr.io/rthomas134/task-tracker (see the run's Summary). Kubernetes
# replaces pods one at a time (deployment.yaml: maxSurge 1,
# maxUnavailable 0) and only shifts traffic to a new pod once its
# readiness probe (GET /health) passes. If the rollout does not become
# healthy within the timeout, this script says how to roll back.
# ---------------------------------------------------------------------------
set -u

TAG="${1:?usage: scripts/deploy.sh <image-tag>}"
IMAGE="ghcr.io/rthomas134/task-tracker:$TAG"
DEPLOY="deployment/task-tracker"

echo "Deploying $IMAGE"
kubectl set image "$DEPLOY" task-tracker="$IMAGE" || exit 1
kubectl annotate "$DEPLOY" kubernetes.io/change-cause="deploy $TAG via scripts/deploy.sh" --overwrite >/dev/null

if kubectl rollout status "$DEPLOY" --timeout=120s; then
  echo "Deployed $TAG."
  kubectl get pods -l app=task-tracker -o wide
else
  echo
  echo "Rollout did not become healthy. Healthy old pods are still serving."
  echo "Inspect:   kubectl get pods -l app=task-tracker"
  echo "           kubectl describe pod <new-pod>"
  echo "Roll back: kubectl rollout undo $DEPLOY"
  exit 1
fi
