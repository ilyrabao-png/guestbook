#!/usr/bin/env bash
# Run in the course's Linux lab. Each output is captured from an actual command.
set -euo pipefail
cd "$(dirname "$0")"
: "${MY_NAMESPACE:?Set MY_NAMESPACE to your assigned IBM registry/Kubernetes namespace.}"
[[ "$MY_NAMESPACE" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo 'Invalid namespace'; exit 1; }
for tool in docker kubectl ibmcloud; do command -v "$tool" >/dev/null; done
mkdir -p submission .lab-run
IMAGE="us.icr.io/$MY_NAMESPACE/guestbook"
KUBE_NAMESPACE="${KUBE_NAMESPACE:-$MY_NAMESPACE}"
record() {
  local file="$1"; shift
  { printf '$ '; printf '%q ' "$@"; printf '\n'; "$@"; } 2>&1 | tee -a "submission/$file"
}
k() { kubectl --namespace "$KUBE_NAMESPACE" "$@"; }
stage="${1:-help}"
case "$stage" in
  build-v1)
    record 01-build-v1 docker build -t "$IMAGE:v1" .
    record 02-push-v1 docker push "$IMAGE:v1"
    record 02-registry-images ibmcloud cr images
    ;;
  deploy)
    # Never replace an existing deployment from other work.
    if k get deployment guestbook >/dev/null 2>&1; then
      echo 'guestbook already exists. Inspect it before choosing a fresh lab namespace.'; exit 1
    fi
    sed "s/REPLACE_WITH_YOUR_LAB_NAMESPACE/$MY_NAMESPACE/g" deployment.yml > .lab-run/deployment.yml
    record initial-deployment kubectl --namespace "$KUBE_NAMESPACE" apply -f .lab-run/deployment.yml
    record initial-deployment kubectl --namespace "$KUBE_NAMESPACE" apply -f service.yml
    record initial-deployment kubectl --namespace "$KUBE_NAMESPACE" rollout status deployment/guestbook --timeout=180s
    ;;
  hpa)
    record 04-hpa-created kubectl --namespace "$KUBE_NAMESPACE" apply -f hpa.yml
    record 04-hpa-created kubectl --namespace "$KUBE_NAMESPACE" get hpa guestbook
    # REPLICAS may briefly show 0 before the controller observes the deployment.
    # This is a transient status, not minReplicas=0. Preserve what actually prints.
    ;;
  load)
    if k get pod guestbook-load >/dev/null 2>&1; then
      echo 'guestbook-load already exists. Inspect it before continuing.'; exit 1
    fi
    k run guestbook-load --image=busybox:1.37 --restart=Never --labels=app=guestbook-load -- sh -c \
      'for i in 1 2 3 4 5 6 7 8 9 10 11 12; do (while true; do wget -q -O /dev/null http://guestbook:3000/; done) & done; wait'
    trap 'k delete pod guestbook-load --ignore-not-found >/dev/null' EXIT
    scaled=0
    for ((attempt=0;attempt<60;attempt++)); do
      record 05-hpa-scaled kubectl --namespace "$KUBE_NAMESPACE" get hpa guestbook
      record 05-hpa-scaled kubectl --namespace "$KUBE_NAMESPACE" get deployment guestbook
      replicas="$(k get deployment guestbook -o jsonpath='{.status.readyReplicas}')"
      if [[ "${replicas:-0}" -gt 1 ]]; then scaled=1; break; fi
      sleep 5
    done
    [[ "$scaled" == 1 ]] || { echo 'No increased ready replicas observed. Check metrics-server and quotas.'; exit 1; }
    ;;
  update)
    [[ -f .lab-run/deployment.yml ]] || { echo 'Run deploy first'; exit 1; }
    context="$(mktemp -d)"
    trap 'rm -rf -- "$context"' EXIT
    cp Dockerfile main.go "$context/"
    cp -R public "$context/"
    cp versions/v2/index.html "$context/public/index.html"
    record build-v2 docker build -t "$IMAGE:v2" "$context"
    record 06-push-v2 docker push "$IMAGE:v2"
    sed -i 's/guestbook:v1/guestbook:v2/; s/cpu: 20m/cpu: 2m/; s/cpu: 50m/cpu: 5m/; s/Initial v1 deployment; CPU request 20m, limit 50m/v2 update; CPU request 2m, limit 5m/' .lab-run/deployment.yml
    # Run from .lab-run so the required apply command names deployment.yml.
    (
      cd .lab-run
      { printf '$ kubectl --namespace %s apply -f deployment.yml\n' "$KUBE_NAMESPACE";
        kubectl --namespace "$KUBE_NAMESPACE" apply -f deployment.yml;
      } 2>&1 | tee -a ../submission/07-apply-updated-deployment
    )
    record update-status kubectl --namespace "$KUBE_NAMESPACE" rollout status deployment/guestbook --timeout=180s
    ;;
  history)
    record 09-rollout-history kubectl --namespace "$KUBE_NAMESPACE" rollout history deployment/guestbook
    record 09-rollout-history kubectl --namespace "$KUBE_NAMESPACE" rollout history deployment/guestbook --revision=2
    ;;
  rollback)
    record rollback kubectl --namespace "$KUBE_NAMESPACE" rollout undo deployment/guestbook --to-revision=1
    record rollback kubectl --namespace "$KUBE_NAMESPACE" rollout status deployment/guestbook --timeout=180s
    record 10-replicasets-after-rollback kubectl --namespace "$KUBE_NAMESPACE" get rs -l app=guestbook
    ;;
  *) printf 'Stages (run in order): build-v1, deploy, hpa, load, update, history, rollback\n' ;;
esac
