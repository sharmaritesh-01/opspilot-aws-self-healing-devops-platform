# All steps, Phase 0 to 11

Every command is one line. Run them one at a time.

## Phase 0: Prepare (manual, once)

1. Create IAM user `selfheal-admin` with `AdministratorAccess` (learning account), enable MFA, create a CLI access key.
2. Install Terraform 1.10 or newer and AWS CLI v2 from their official install pages. Git is also needed. Docker is needed only for the local test in Phase 2.
3. Configure the CLI:
```
aws configure
```
4. Confirm the identity:
```
aws sts get-caller-identity
```
The budget alert and the EC2 key pair are created by Terraform, so you do not create them by hand.

**Done when:** your IAM user is shown.

## Phase 1: GitHub repository

Do this from the extracted `selfheal` folder. Create an empty repo on GitHub first.
```
git init
```
```
git add .
```
```
git commit -m "SelfHeal initial commit"
```
```
git branch -M main
```
```
git remote add origin https://github.com/YOURNAME/selfheal.git
```
```
git push -u origin main
```
**Done when:** the folders are visible on GitHub.

## Phase 2: App locally (optional, needs Docker)

```
docker compose -f app/docker-compose.yml up --build -d
```
```
curl localhost:8000/health
```
```
curl -X POST localhost:8000/incidents -H 'Content-Type: application/json' -d '{"title":"test","severity":"high"}'
```
```
curl localhost:8000/incidents
```
```
curl -s localhost:8000/metrics
```
```
docker compose -f app/docker-compose.yml down
```
**Done when:** you can create and list an incident.

## Phase 3: Build AWS (one apply builds Phases 3 to 8)

```
cd terraform/envs/dev
```
Optional, for the budget email:
```
cp terraform.tfvars.example terraform.tfvars
```
Edit `terraform.tfvars`, then run:
```
terraform init
```
```
terraform fmt -recursive ../..
```
```
terraform validate
```
```
terraform apply
```
Read the plan, then type `yes`. Apply takes about 10 to 15 minutes. The servers then need **another 10 to 15 minutes** to configure themselves.

Watch the ops server:
```
ssh -i selfheal-key.pem ubuntu@OPS_IP "sudo tail -f /var/log/cloud-init-output.log"
```
If it failed part way, run the setup again:
```
ssh -i selfheal-key.pem ubuntu@OPS_IP "sudo selfheal-bootstrap"
```
Check the app:
```
curl http://ALB_DNS/health
```
```
curl http://ALB_DNS/incidents
```
```
aws ssm describe-instance-information --region ap-south-1
```
**Done when:** health is ok, incidents returns `[]`, and the app instances are listed in SSM.

### Optional: remote state in S3

Create the bucket (use your own unique name):
```
aws s3api create-bucket --bucket selfheal-tfstate-YOURNAME-1234 --region ap-south-1 --create-bucket-configuration LocationConstraint=ap-south-1
```
```
aws s3api put-bucket-versioning --bucket selfheal-tfstate-YOURNAME-1234 --versioning-configuration Status=Enabled
```
```
cp backend.tf.example backend.tf
```
Edit the bucket name in `backend.tf`, then:
```
terraform init -migrate-state
```
S3 native locking (`use_lockfile`) replaces the DynamoDB lock table, which Terraform has deprecated.

## Phase 4: Ansible rolling deploy

Terraform already ran `ansible/ops.yml` on the ops server. Log in:
```
ssh -i selfheal-key.pem ubuntu@OPS_IP
```
```
cd /opt/selfheal/ansible
```
```
ansible-inventory --graph
```
```
ansible-playbook deploy.yml -e image_tag=bootstrap
```
In a second terminal on your laptop (Linux):
```
watch -n 1 curl -s http://ALB_DNS/health
```
**Done when:** the playbook is green on both app servers and health never failed.

## Phase 5: Jenkins

1. Get the first password (on the ops server):
```
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```
2. Open `http://OPS_IP:8080`, paste it, choose **Install suggested plugins**, create your user.
3. New Item, name `selfheal`, type **Pipeline**.
4. Definition **Pipeline script from SCM**, SCM **Git**, your repo URL, branch `*/main`, Script Path `jenkins/Jenkinsfile`. For a private repo add a GitHub token as a credential.
5. Click **Build Now**. After the first run, SCM polling every 3 minutes is active.

Broken build test: add this line at the top of `app/app.py`, commit and push: `raise RuntimeError("broken")`. The deploy health check fails and the pipeline rolls back. Revert the commit afterwards.

**Done when:** a good change deploys and a broken one rolls back.

## Phase 6: Monitoring

1. Prometheus: `http://OPS_IP:9090/targets`, both app servers must be UP.
2. Grafana: `http://OPS_IP:3000`, user `admin`. Get the password on your laptop:
```
terraform output -raw grafana_password
```
3. Dashboards **SelfHeal App** and **Node Exporter Full** are preloaded. If the second one is missing, import ID `1860` by hand.

**Done when:** targets are UP and AppDown fires about a minute after stopping the container (Phase 7 test).

## Phase 7: Self-healing

On your laptop, from the project root:
```
bash scripts/chaos-1-container-crash.sh
```
Check the action log:
```
aws dynamodb scan --table-name selfheal-actions --region ap-south-1
```
Safe actions only: restart a container and clean logs. Nothing deletes data or terminates servers.

**Done when:** the container returns without you touching it and DynamoDB shows the action.

## Phase 8: Cost guard

Stops at 8 PM IST and starts at 9 AM IST. Test it without waiting:
```
aws lambda invoke --function-name selfheal-cost-guard --payload '{"action":"stop"}' --cli-binary-format raw-in-base64-out --region ap-south-1 stop.json
```
```
aws lambda invoke --function-name selfheal-cost-guard --payload '{"action":"start"}' --cli-binary-format raw-in-base64-out --region ap-south-1 start.json
```
Wait until RDS shows `stopped` before running start. To measure savings, compare a week with `enable_cost_schedule = false` and a week with `true` in Cost Explorer.

Command to Check the database, and repeat until it shows stopped/available:
```
aws rds describe-db-instances --db-instance-identifier selfheal-primary --region ap-south-1 --query 'DBInstances[0].DBInstanceStatus' --output text
```

## Phase 9: DR drill

Follow [DR-RUNBOOK.md](DR-RUNBOOK.md).

## Phase 10: Chaos tests

From the project root, one at a time, recording results in [CHAOS-RESULTS.md](CHAOS-RESULTS.md):
```
bash scripts/chaos-1-container-crash.sh
```
```
bash scripts/chaos-2-instance-loss.sh
```
```
bash scripts/chaos-3-disk-fill.sh
```
```
bash scripts/chaos-4-traffic-spike.sh
```
Bad deploy is the broken build test in Phase 5. Run these only against your own dev stack.

## Phase 11: Publish

1. Add screenshots to `docs/`: Grafana, Jenkins stages, Prometheus alert, DynamoDB log, Terraform apply.
2. Search history for secrets:
```
git log -p | grep -i -E 'password|secret|AKIA'
```
Matches on variable names are expected. Real values are not.
```
git tag v1.0
```
```
git push --tags
```

## Cleanup (end of every session)

If a DR replica exists, delete it first:
```
bash scripts/dr-8-cleanup.sh
```
```
terraform destroy
```
Next day, check Billing, Elastic IPs and NAT gateways.

## Troubleshooting

| Symptom | Fix |
|---|---|
| ALB returns 502 or 503 right after apply | Wait for the ops server to push the first image, then check `/var/log/cloud-init-output.log` |
| Cannot open Jenkins or SSH | Your public IP changed. Run `terraform apply` again |
| Backup retention error on RDS | Set `db_backup_retention = 1` in `terraform.tfvars` |
| Instance type not allowed | AWS Free plan limit. Upgrade the plan or pick an allowed type |
| Instances not in SSM | Check the NAT gateway and the instance role |
| Prometheus finds no targets | Check the ops role and metadata hop limit 2 |
| State lock stuck | `terraform force-unlock LOCK_ID` |
