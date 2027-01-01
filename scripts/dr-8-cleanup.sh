#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on your laptop. Afterwards run terraform apply, then redeploy (see docs/DR-RUNBOOK.md)
aws rds delete-db-instance --db-instance-identifier selfheal-replica --skip-final-snapshot >/dev/null
aws rds wait db-instance-deleted --db-instance-identifier selfheal-replica
echo "replica deleted"
