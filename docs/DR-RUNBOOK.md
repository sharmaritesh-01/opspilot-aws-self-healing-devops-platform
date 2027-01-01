# DR runbook: Level 1 (read replica, promote, repoint)

Owner: operator (you). Needs: a running stack, `db_backup_retention` of at least 1.

One change from the original plan: "stop the heartbeat and treat the primary as lost" leaves the app connected to a healthy primary, so no downtime would be measured. Here step 4 really isolates the primary.

Copy the scripts to the ops server first (laptop, project root):
```
scp -i terraform/envs/dev/selfheal-key.pem scripts/dr-2-heartbeat.sh scripts/dr-3-request-log.sh scripts/dr-6-repoint.sh scripts/dr-7-measure.sh ubuntu@OPS_IP:~/
```

| Step | Where | Command |
|---|---|---|
| 1. Create replica | laptop | `bash scripts/dr-1-create-replica.sh` |
| 2. Start heartbeat | ops, terminal 1 | `bash dr-2-heartbeat.sh` |
| 3. Start request log | ops, terminal 2 | `bash dr-3-request-log.sh` |
| 4. Disaster (T0) | laptop | `bash scripts/dr-4-disaster.sh` |
| 5. Promote | laptop | `bash scripts/dr-5-promote.sh` |
| 6. Repoint app | ops, terminal 3 | `bash dr-6-repoint.sh` |
| 7. Measure | ops | `bash dr-7-measure.sh` |

Stop terminal 1 and 2 with Ctrl+C after `200` returns, before step 7. Screenshot the results.

RTO = first failed request to first 200. RPO = last successful heartbeat minus newest heartbeat on the promoted DB.

## Fail back

```
bash scripts/dr-8-cleanup.sh
```
```
terraform -chdir=terraform/envs/dev apply
```
Then on the ops server:
```
cd /opt/selfheal/ansible
```
```
ansible-playbook deploy.yml -e image_tag=bootstrap
```
Use your latest tag (`b1`, `b2`, ...) instead of `bootstrap` if Jenkins has deployed.

## Measured results

| Date | RTO (s) | RPO (s) | Notes |
|---|---|---|---|
| 2027-01-02 | 217 | 0.0 | Manual failover to same-region read replica |

## Level 2 (stretch, manual): cross-region

1. Create a KMS key in `ap-southeast-1`.
```
aws kms create-key --region ap-southeast-1 --query KeyMetadata.Arn --output text
```
2. Create the cross-region replica (replace ACCOUNT and KEY_ARN).
```
aws rds create-db-instance-read-replica --region ap-southeast-1 --db-instance-identifier selfheal-dr --source-db-instance-identifier arn:aws:rds:ap-south-1:ACCOUNT:db:selfheal-primary --source-region ap-south-1 --kms-key-id KEY_ARN
```
This uses the default VPC of the DR region. The app tier for that region (`envs/dr`) is not included: you need a second Terraform environment with its own state and names. Only claim this level if you build and test it.

3. Delete the replica right after the drill.
```
aws rds delete-db-instance --region ap-southeast-1 --db-instance-identifier selfheal-dr --skip-final-snapshot
```
