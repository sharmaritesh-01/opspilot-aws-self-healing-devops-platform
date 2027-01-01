variable "project" { type = string }
variable "region" { type = string }
variable "account_id" { type = string }
variable "ecr_arn" { type = string }
variable "bundle_arn" { type = string }

locals {
  secrets = "arn:aws:secretsmanager:${var.region}:${var.account_id}:secret:${var.project}"
  params  = "arn:aws:ssm:${var.region}:${var.account_id}:parameter/${var.project}/*"

  assume = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  pull = [
    { Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
    {
      Effect   = "Allow"
      Action   = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage", "ecr:DescribeImages"]
      Resource = var.ecr_arn
    },
  ]
}

resource "aws_iam_role" "app" {
  name               = "${var.project}-app-${var.region}"
  assume_role_policy = local.assume
}

resource "aws_iam_role" "ops" {
  name               = "${var.project}-ops-${var.region}"
  assume_role_policy = local.assume
}

resource "aws_iam_role_policy_attachment" "ssm" {
  for_each   = { app = aws_iam_role.app.name, ops = aws_iam_role.ops.name }
  role       = each.value
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "app" {
  name = "app"
  role = aws_iam_role.app.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(local.pull, [
      { Effect = "Allow", Action = ["secretsmanager:GetSecretValue"], Resource = "${local.secrets}/db-*" },
      { Effect = "Allow", Action = ["ssm:GetParameter"], Resource = local.params },
    ])
  })
}

resource "aws_iam_role_policy" "ops" {
  name = "ops"
  role = aws_iam_role.ops.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(local.pull, [
      {
        Effect   = "Allow"
        Action   = ["ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage"]
        Resource = var.ecr_arn
      },
      { Effect = "Allow", Action = ["secretsmanager:GetSecretValue"], Resource = "${local.secrets}/*" },
      { Effect = "Allow", Action = ["secretsmanager:PutSecretValue"], Resource = "${local.secrets}/db-*" },
      { Effect = "Allow", Action = ["ssm:GetParameter", "ssm:PutParameter"], Resource = local.params },
      { Effect = "Allow", Action = ["ec2:DescribeInstances", "ec2:DescribeTags", "ec2:DescribeAvailabilityZones", "ec2:DescribeRegions"], Resource = "*" },
      { Effect = "Allow", Action = ["rds:DescribeDBInstances"], Resource = "*" },
      { Effect = "Allow", Action = ["s3:ListBucket"], Resource = var.bundle_arn },
      { Effect = "Allow", Action = ["s3:GetObject"], Resource = "${var.bundle_arn}/*" },
    ])
  })
}

resource "aws_iam_instance_profile" "app" {
  name = "${var.project}-app-${var.region}"
  role = aws_iam_role.app.name
}

resource "aws_iam_instance_profile" "ops" {
  name = "${var.project}-ops-${var.region}"
  role = aws_iam_role.ops.name
}

output "ops_role_id" { value = aws_iam_role.ops.id }

output "app_instance_profile" {
  value      = aws_iam_instance_profile.app.name
  depends_on = [aws_iam_role_policy.app, aws_iam_role_policy_attachment.ssm]
}
output "ops_instance_profile" {
  value      = aws_iam_instance_profile.ops.name
  depends_on = [aws_iam_role_policy.ops, aws_iam_role_policy_attachment.ssm]
}
