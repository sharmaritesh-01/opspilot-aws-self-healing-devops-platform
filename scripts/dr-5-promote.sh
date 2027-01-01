#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on your laptop once req.log shows errors
aws rds promote-read-replica --db-instance-identifier selfheal-replica >/dev/null
sleep 60
aws rds wait db-instance-available --db-instance-identifier selfheal-replica
aws rds describe-db-instances --db-instance-identifier selfheal-replica --query 'DBInstances[0].Endpoint.Address' --output text
