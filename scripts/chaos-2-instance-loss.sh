#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
IID=$(aws ec2 describe-instances --filters Name=tag:Project,Values=selfheal Name=tag:Role,Values=app Name=instance-state-name,Values=running --query "Reservations[0].Instances[0].InstanceId" --output text)
echo "target: $IID"
TG=$(aws elbv2 describe-target-groups --names selfheal-tg --query 'TargetGroups[0].TargetGroupArn' --output text)
ALB=$(aws elbv2 describe-load-balancers --names selfheal-alb --query 'LoadBalancers[0].DNSName' --output text)
aws ec2 terminate-instances --instance-ids "$IID" >/dev/null
START=$(date +%s); ERRORS=0
sleep 30
while true; do
  [ "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "http://$ALB/health" || true)" = "200" ] || ERRORS=$((ERRORS+1))
  N=$(aws elbv2 describe-target-health --target-group-arn "$TG" --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy' && Target.Id!='$IID'])" --output text)
  [ "$N" -ge 2 ] && break
  sleep 5
done
echo "2 healthy targets after $(( $(date +%s) - START )) seconds, failed requests seen: $ERRORS"
