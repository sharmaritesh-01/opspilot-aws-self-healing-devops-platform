#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on your laptop
SG=$(aws rds describe-db-instances --db-instance-identifier selfheal-primary --query 'DBInstances[0].VpcSecurityGroups[0].VpcSecurityGroupId' --output text)
aws rds create-db-instance-read-replica --db-instance-identifier selfheal-replica --source-db-instance-identifier selfheal-primary --vpc-security-group-ids "$SG" --no-publicly-accessible >/dev/null
aws rds wait db-instance-available --db-instance-identifier selfheal-replica
echo "replica is available"
