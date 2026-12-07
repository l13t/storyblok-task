#!/usr/bin/env bash
# Waits until the new api and worker are promoted, or fails when Flagger rolled one back.
# Reads metrics from Amazon Managed Prometheus, so no cluster access is needed.
set -euo pipefail

: "${AMP_ENDPOINT:?}" "${API_DIGEST:?}" "${WORKER_DIGEST:?}" "${AWS_REGION:?}"

# Prints the value of a query that returns one number.
query() {
  curl -fsS --retry 3 --aws-sigv4 "aws:amz:$AWS_REGION:aps" \
    --user "$AWS_ACCESS_KEY_ID:$AWS_SECRET_ACCESS_KEY" \
    -H "x-amz-security-token: $AWS_SESSION_TOKEN" \
    --data-urlencode "query=$1" "${AMP_ENDPOINT%/}/api/v1/query" |
    jq -er '.data.result[0].value[1] | tonumber'
}

wait_for() {
  local app=$1 digest=$2 deadline=$3
  local info="kube_pod_container_info{namespace=\"cloudnova\"" new old seen status failed
  while (($(date +%s) < deadline)); do
    new=$(query "count($info,pod=~\"$app-primary-.*\",image_spec=~\".*@$digest\"}) or vector(0)") || new=0
    old=$(query "count($info,pod=~\"$app-primary-.*\",image_spec!~\".*@$digest\"}) or vector(0)") || old=1
    if ((new > 0 && old == 0)); then
      echo "$app: new version promoted"
      return 0
    fi
    # Status 2 = rolled back. It counts only if a canary pod ran this digest in this run.
    seen=$(query "count(max_over_time($info,pod=~\"$app-[^-]+-[^-]+\",image_spec=~\".*@$digest\"}[60m])) or vector(0)") || seen=0
    status=$(query "max(flagger_canary_status{name=\"$app\"}) or vector(0)") || status=0
    if ((seen > 0 && status == 2)); then
      echo "::error::$app: canary failed, Flagger rolled back. The old version serves all traffic."
      return 1
    fi
    failed=$(query 'max(kube_job_status_failed{namespace="cloudnova",job_name="migrate"}) or vector(0)') || failed=0
    if ((failed > 0 && $(date +%s) > start + 300)); then
      echo "::error::database migration failed, nothing was deployed"
      return 1
    fi
    sleep 30
  done
  echo "::error::$app: no result in time. Check Flux in the cluster."
  return 1
}

start=$(date +%s)
wait_for api "$API_DIGEST" $((start + 75 * 60))
wait_for worker "$WORKER_DIGEST" $((start + 110 * 60))
