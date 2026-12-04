# Guestbook container final project

Based on the official IBM Skills Network Guestbook starter.

Prepared source artifacts:
- v1/guestbook/Dockerfile: completed multi-stage build with COPY and EXPOSE.
- v1/guestbook/public/index.html: exact original v1 HTML from the starter.
- v1/guestbook/versions/v2/index.html: updated title and heading Guestbook – v2.
- v1/guestbook/deployment.yml, service.yml, hpa.yml: lab configuration.

## Run in the assigned Skills Network Linux lab

Set MY_NAMESPACE to your assigned IBM registry namespace. Set KUBE_NAMESPACE
separately if the Kubernetes namespace differs. Use an already authenticated
IBM Cloud and Kubernetes lab session. The deployment template's registry
namespace is deliberately a placeholder until the lab namespace is known.

From v1/guestbook, run these stages in order:

    bash run-lab.sh build-v1
    bash run-lab.sh deploy
    bash run-lab.sh hpa
    bash run-lab.sh load
    bash run-lab.sh update
    bash run-lab.sh history
    bash run-lab.sh rollback

Each stage records its actual commands and output under submission. The
script does not generate fictional digests, counts, rollout events or successes.
It refuses to overwrite an existing Guestbook deployment from another lab run.
The original v1 source stays intact while the v2 image is built in a temporary
context. The updated deployment uses v2 and CPU requests/limits of 2m/5m.

## Current verification limits

Source files are prepared. The preparation machine has no running Docker engine,
no configured Kubernetes cluster and no IBM Cloud CLI. No successful Docker build,
cloud push, autoscaling, rollout or rollback is claimed. Actual runtime evidence
for Tasks 2, 4, 5, 6, 7, 9 and 10 is still required.

An HPA can initially show zero observed replicas before its controller reports
status. This is transient; the valid configuration uses minReplicas=1. Preserve
actual output if it already reports one replica.
