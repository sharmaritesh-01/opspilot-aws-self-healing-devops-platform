#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on your laptop. Cuts all traffic to the primary by swapping its security group.
SG=$(aws ec2 describe-security-groups --filters Name=group-name,Values=selfheal-dbdown --query 'SecurityGroups[0].GroupId' --output text)
aws rds modify-db-instance --db-instance-identifier selfheal-primary --vpc-security-group-ids "$SG" --apply-immediately >/dev/null
echo "T0 $(date +%s): primary is being isolated"
