#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on the ops server, terminal 1. Ctrl+C after promotion.
source /etc/selfheal/ops.env
SEC=$(aws secretsmanager get-secret-value --secret-id selfheal/db --query SecretString --output text)
HOST=$(echo "$SEC" | jq -r .host)
export MYSQL_PWD=$(echo "$SEC" | jq -r .password)
: > ~/hb.log
while true; do
  if mysql --connect-timeout=2 -h "$HOST" -u admin selfheal -e 'INSERT INTO heartbeat VALUES (NULL, NOW(3))' 2>/dev/null; then date +%s.%N >> ~/hb.log; else echo "write failed"; fi
  sleep 1
done
