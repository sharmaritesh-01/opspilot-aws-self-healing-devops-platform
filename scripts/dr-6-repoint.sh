#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Run on the ops server, terminal 3
source /etc/selfheal/ops.env
NEW=$(aws rds describe-db-instances --db-instance-identifier selfheal-replica --query 'DBInstances[0].Endpoint.Address' --output text)
SEC=$(aws secretsmanager get-secret-value --secret-id selfheal/db --query SecretString --output text)
aws secretsmanager put-secret-value --secret-id selfheal/db --secret-string "$(echo "$SEC" | jq -c --arg h "$NEW" '.host=$h')" >/dev/null
TAG=$(aws ssm get-parameter --name /selfheal/image_tag --query Parameter.Value --output text)
cd /opt/selfheal/ansible
ansible-playbook deploy.yml -e image_tag="$TAG"
