#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on the ops server, terminal 2. Ctrl+C once it shows 200 again.
source /etc/selfheal/ops.env
: > ~/req.log
while true; do
  echo "$(date +%s.%N) $(curl -s -m 8 -o /dev/null -w '%{http_code}' "http://$ALB_DNS/ready" || true)" | tee -a ~/req.log
  sleep 1
done
