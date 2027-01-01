#!/bin/bash
set -euo pipefail
export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-ap-south-1}
# Needs ab: sudo apt install -y apache2-utils
ALB=$(aws elbv2 describe-load-balancers --names selfheal-alb --query 'LoadBalancers[0].DNSName' --output text)
echo "started $(date)"
ab -t 600 -n 1000000 -c 100 "http://$ALB/incidents"
aws autoscaling describe-scaling-activities --auto-scaling-group-name selfheal-asg --max-items 5 --query 'Activities[].[StartTime,Description]' --output table
