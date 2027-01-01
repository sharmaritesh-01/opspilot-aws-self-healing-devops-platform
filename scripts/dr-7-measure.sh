#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on the ops server after req.log shows 200 again
source /etc/selfheal/ops.env
SEC=$(aws secretsmanager get-secret-value --secret-id selfheal/db --query SecretString --output text)
export MYSQL_PWD=$(echo "$SEC" | jq -r .password)
NEWEST=$(mysql -N -h "$(echo "$SEC" | jq -r .host)" -u admin selfheal -e 'SELECT UNIX_TIMESTAMP(MAX(ts)) FROM heartbeat')
LAST=$(tail -1 ~/hb.log)
awk '$2!=200 && !t0 {t0=$1} t0 && $2==200 {printf "RTO seconds: %.0f\n", $1-t0; exit}' ~/req.log
awk -v a="$LAST" -v b="$NEWEST" 'BEGIN{d=a-b; if (d<0) d=0; printf "RPO seconds: %.1f\n", d}'
