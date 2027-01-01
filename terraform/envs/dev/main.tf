data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "me" {}

data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

data "http" "my_ip" {
  count = var.my_ip_cidr == "" ? 1 : 0
  url   = "https://checkip.amazonaws.com"
}

locals {
  root      = abspath("${path.module}/../../..")
  my_ip     = var.my_ip_cidr != "" ? var.my_ip_cidr : "${chomp(data.http.my_ip[0].response_body)}/32"
  ami_id    = data.aws_ssm_parameter.ubuntu.insecure_value
  account   = data.aws_caller_identity.me.account_id
  registry  = "${local.account}.dkr.ecr.${var.region}.amazonaws.com"
  bundle    = fileset(local.root, "{app,ansible,jenkins,monitoring}/**")
  skip_file = "(__pycache__|\\.pyc$|\\.tftpl$|docker-compose\\.local)"
}

# SSH key (generated for you, saved next to this file as selfheal-key.pem)
resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "ssh" {
  key_name   = "${var.project}-key"
  public_key = tls_private_key.ssh.public_key_openssh
}

resource "local_sensitive_file" "ssh" {
  filename        = "${path.module}/selfheal-key.pem"
  content         = tls_private_key.ssh.private_key_openssh
  file_permission = "0400"
}

resource "random_password" "grafana" {
  length  = 20
  special = false
}

resource "random_password" "webhook" {
  length  = 40
  special = false
}

module "vpc" {
  source  = "../../modules/vpc"
  project = var.project
  azs     = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "security" {
  source  = "../../modules/security"
  project = var.project
  vpc_id  = module.vpc.vpc_id
  my_ip   = local.my_ip
}

module "ecr_secrets" {
  source           = "../../modules/ecr_secrets"
  project          = var.project
  ssh_private_key  = tls_private_key.ssh.private_key_openssh
  grafana_password = random_password.grafana.result
}

module "rds" {
  source           = "../../modules/rds"
  project          = var.project
  subnet_ids       = module.vpc.db_subnet_ids
  sg_id            = module.security.rds_sg_id
  instance_class   = var.db_instance_class
  backup_retention = var.db_backup_retention
  db_secret_id     = module.ecr_secrets.db_secret_id
}

# Files the ops server downloads on first boot
resource "aws_s3_bucket" "bundle" {
  bucket_prefix = "${var.project}-bundle-"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "bundle" {
  bucket                  = aws_s3_bucket.bundle.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "bundle" {
  for_each    = toset([for f in local.bundle : f if length(regexall(local.skip_file, f)) == 0])
  bucket      = aws_s3_bucket.bundle.id
  key         = "bundle/${each.value}"
  source      = "${local.root}/${each.value}"
  source_hash = filemd5("${local.root}/${each.value}")
}

module "iam" {
  source     = "../../modules/iam"
  project    = var.project
  region     = var.region
  account_id = local.account
  ecr_arn    = module.ecr_secrets.ecr_arn
  bundle_arn = aws_s3_bucket.bundle.arn
}

module "alb_asg" {
  source            = "../../modules/alb_asg"
  project           = var.project
  region            = var.region
  vpc_id            = module.vpc.vpc_id
  public_subnet_ids = module.vpc.public_subnet_ids
  app_subnet_ids    = module.vpc.app_subnet_ids
  alb_sg_id         = module.security.alb_sg_id
  app_sg_id         = module.security.app_sg_id
  instance_profile  = module.iam.app_instance_profile
  ami_id            = local.ami_id
  instance_type     = var.app_instance_type
  key_name          = aws_key_pair.ssh.key_name
  registry          = local.registry

  # NAT, secrets and IAM must exist before instances boot
  depends_on = [module.vpc, module.rds, module.iam]
}

# Lets the deploy playbook drain one server at a time
resource "aws_iam_role_policy" "ops_deploy" {
  name = "deploy"
  role = module.iam.ops_role_id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["elasticloadbalancing:DeregisterTargets", "elasticloadbalancing:RegisterTargets"], Resource = module.alb_asg.target_group_arn },
      { Effect = "Allow", Action = ["elasticloadbalancing:DescribeTargetHealth"], Resource = "*" },
    ]
  })
}

module "remediation" {
  source      = "../../modules/remediation"
  project     = var.project
  region      = var.region
  account_id  = local.account
  token       = random_password.webhook.result
  source_file = "${local.root}/lambdas/auto_remediate.py"
}

resource "aws_s3_object" "alertmanager" {
  bucket = aws_s3_bucket.bundle.id
  key    = "bundle/monitoring/alertmanager.yml"
  content = templatefile("${local.root}/monitoring/alertmanager.yml.tftpl", {
    url   = module.remediation.function_url
    token = random_password.webhook.result
  })
}

resource "aws_s3_object" "prometheus" {
  bucket  = aws_s3_bucket.bundle.id
  key     = "bundle/monitoring/prometheus.yml"
  content = templatefile("${local.root}/monitoring/prometheus.yml.tftpl", { region = var.region })
}

module "ops" {
  source           = "../../modules/ops"
  project          = var.project
  region           = var.region
  subnet_id        = module.vpc.public_subnet_ids[0]
  sg_id            = module.security.ops_sg_id
  instance_profile = module.iam.ops_instance_profile
  ami_id           = local.ami_id
  instance_type    = var.ops_instance_type
  key_name         = aws_key_pair.ssh.key_name
  registry         = local.registry
  alb_dns          = module.alb_asg.alb_dns
  bucket           = aws_s3_bucket.bundle.id
  target_group_arn = module.alb_asg.target_group_arn

  depends_on = [
    module.vpc, module.rds, module.iam, module.ecr_secrets,
    aws_s3_object.bundle, aws_s3_object.alertmanager, aws_s3_object.prometheus,
    aws_iam_role_policy.ops_deploy,
  ]
}

module "cost_guard" {
  source      = "../../modules/cost_guard"
  project     = var.project
  region      = var.region
  account_id  = local.account
  asg_name    = module.alb_asg.asg_name
  db_id       = module.rds.db_identifier
  enabled     = var.enable_cost_schedule
  source_file = "${local.root}/lambdas/cost_guard.py"
}

resource "aws_budgets_budget" "monthly" {
  count        = var.alert_email == "" ? 0 : 1
  name         = "${var.project}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}
