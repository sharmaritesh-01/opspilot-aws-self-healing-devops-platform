#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
IID=$(aws ec2 describe-instances --filters Name=tag:Project,Values=selfheal Name=tag:Role,Values=app Name=instance-state-name,Values=running --query "Reservations[0].Instances[0].InstanceId" --output text)
echo "target: $IID"
run(){ aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript --parameters "{\"commands\":[\"$1\"]}" --query Command.CommandId --output text; }
out(){ sleep 4; aws ssm get-command-invocation --command-id "$1" --instance-id "$IID" --query StandardOutputContent --output text; }
out "$(run 'docker stop selfheal-app')"
START=$(date +%s)
until [ "$(out "$(run 'docker inspect -f {{.State.Running}} selfheal-app')")" = "true" ]; do echo "waiting..."; done
echo "recovered in $(( $(date +%s) - START )) seconds"
