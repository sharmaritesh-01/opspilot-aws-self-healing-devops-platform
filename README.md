# SelfHeal: a self-healing Incident Tracker on AWS

Flask + MySQL app on a VPC with ALB, Auto Scaling and RDS. Terraform builds it, Ansible and Jenkins deploy it, Prometheus and Grafana watch it, a Lambda fixes common failures and another stops dev resources at night.

**Start here: [docs/STEPS.md](docs/STEPS.md)**

## Architecture

```mermaid
flowchart LR
  U[User] --> ALB
  ALB --> ASG[App instances, private subnets]
  ASG --> RDS[(RDS MySQL 8.4)]
  GH[GitHub] --> J[Jenkins on ops server]
  J --> ECR
  J -->|Ansible| ASG
  ECR --> ASG
  P[Prometheus] -->|scrape| ASG
  P --> AM[Alertmanager] --> L[Lambda] -->|SSM Run Command| ASG
  L --> D[(DynamoDB log)]
  EB[EventBridge] --> CG[Cost guard Lambda] --> ASG
  CG --> RDS
  G[Grafana] --> P
```

## Tech

| Area | Tool |
|---|---|
| Infrastructure | Terraform |
| App | Python, Flask, gunicorn, MySQL |
| Delivery | Docker, ECR, Jenkins, Trivy, Ansible |
| Monitoring | Prometheus, Alertmanager, Grafana |
| Automation | Lambda, SSM, DynamoDB, EventBridge |

## Deploy and destroy

See docs/STEPS.md.

## Cost notes

NAT gateway, ALB, RDS, the EC2 instances and public IPv4 addresses bill while they exist. Destroy at the end of each session. The night schedule stops only the app instances and RDS; NAT, ALB and the ops server keep billing.

## Honest limitations

- Single NAT gateway (no NAT redundancy).
- HTTP only, no TLS certificate or domain.
- Lambda Function URL is public and protected by a shared token.
- Secrets are stored in Terraform state. Keep the state private.
- The app connects to MySQL as the admin user.
- One SSH key is used for the ops and app servers.
- Cross-region DR is documented but not automated.
