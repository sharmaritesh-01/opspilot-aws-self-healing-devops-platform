#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
IID=$(aws ec2 describe-instances --filters Name=tag:Project,Values=selfheal Name=tag:Role,Values=app Name=instance-state-name,Values=running --query "Reservations[0].Instances[0].InstanceId" --output text)
echo "target: $IID"
# Fills the root disk until about 10% is free, so DiskHigh (below 20%) fires after 5 minutes
CMD='SIZE=$(df --output=size -B1 / | tail -1); AVAIL=$(df --output=avail -B1 / | tail -1); fallocate -l $((AVAIL - SIZE / 10)) /tmp/chaos-fill; df -h /'
aws ssm send-command --instance-ids "$IID" --document-name AWS-RunShellScript --parameters "{\"commands\":[\"$CMD\"]}" --query Command.CommandId --output text
echo "started $(date). Watch Prometheus Alerts and the selfheal-actions table."
