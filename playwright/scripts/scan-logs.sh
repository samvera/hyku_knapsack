#!/usr/bin/env bash
# Fails when the web pods logged a 500 in the minutes after the deploy.
#
#   NAMESPACE=hyku-staging SINCE=10m ./scripts/scan-logs.sh
#
# NAMESPACE  the deployment's Kubernetes namespace (required)
# SELECTOR   label selector for the web pods (default: app.kubernetes.io/component=web)
# SINCE      how far back to read, as kubectl --since takes it (default: 10m)
#
# Needs kubectl pointed at the cluster, as the deploy job already has.
set -euo pipefail

: "${NAMESPACE:?Set NAMESPACE to the deployment namespace}"
SELECTOR="${SELECTOR:-app.kubernetes.io/component=web}"
SINCE="${SINCE:-10m}"

logs="$(kubectl logs --namespace "$NAMESPACE" --selector "$SELECTOR" --since "$SINCE" --all-containers --prefix --tail=-1 --max-log-requests 20)"
# Rails logs "Completed 500 Internal Server Error"; nginx and puma access logs put the status after the request line.
errors="$(grep -E 'Completed 5[0-9]{2} |" 5[0-9]{2} [0-9]+' <<<"$logs" || true)"

{
  echo "## Web pod 500s (last $SINCE)"
  echo
  if [ -z "$errors" ]; then
    echo "None."
  else
    echo "$(wc -l <<<"$errors" | tr -d ' ') responses:"
    echo
    echo '```'
    head -n 50 <<<"$errors"
    echo '```'
  fi
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"

[ -z "$errors" ]
