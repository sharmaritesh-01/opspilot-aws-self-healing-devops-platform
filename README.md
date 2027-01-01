# SelfHeal: a self-healing Incident Tracker on AWS

Flask + MySQL app on a VPC with ALB, Auto Scaling and RDS. Terraform builds it, Ansible and Jenkins deploy it, Prometheus and Grafana watch it, a Lambda fixes common failures and another stops dev resources at night.

**Start here: [docs/STEPS.md](docs/STEPS.md)**

## Architecture

![SelfHeal architecture](docs/selfheal-architecture-v2.png)

- **Delivery:** GitHub → Jenkins builds and scans → ECR → Ansible rolling deploy
- **Self-healing:** Prometheus → Alertmanager → Lambda → SSM fixes the server
- **Cost control:** EventBridge triggers a Lambda that stops and starts the app servers and database

## Measured results

Each figure comes from a test on my dev stack.

| Test | Result |
|---|---|
| Container crash | Recovered automatically in 77 s |
| Disk filling | Auto-fix triggered after about 6 min |
| Traffic spike | Third server launched after about 6 min |
| Instance termination | No failed requests seen |
| Manual DB failover | RTO 217 s, RPO 0 s under light load |

## Tech

| Area | Tool |
|---|---|
| Infrastructure | Terraform |
| App | Python, Flask, gunicorn, MySQL |
| Delivery | Docker, ECR, Jenkins, Trivy, Ansible |
| Monitoring | Prometheus, Alertmanager, Grafana |
| Automation | Lambda, SSM, DynamoDB, EventBridge |

## Deploy and destroy

See [docs/STEPS.md](docs/STEPS.md). DR steps are in [docs/DR-RUNBOOK.md](docs/DR-RUNBOOK.md) and test results in [docs/CHAOS-RESULTS.md](docs/CHAOS-RESULTS.md).

## Cost notes

NAT gateway, ALB, RDS, the EC2 instances and public IPv4 addresses bill while they exist. Destroy at the end of each session. The night schedule stops only the app instances and RDS; NAT, ALB and the ops server keep billing.

## Honest limitations

- Single NAT gateway (no NAT redundancy).
- HTTP only, no TLS certificate or domain.
- No login on the app, so anyone with the address can add incidents.
- Lambda Function URL is public and protected by a shared token.
- Secrets are stored in Terraform state. Keep the state private.
- The app connects to MySQL as the admin user.
- One SSH key is used for the ops and app servers.
- Cross-region DR is documented but not automated.
