variable "project" { type = string }
variable "region" { type = string }
variable "account_id" { type = string }
variable "asg_name" { type = string }
variable "db_id" { type = string }
variable "enabled" { type = bool }
variable "source_file" { type = string }

data "archive_file" "fn" {
  type        = "zip"
  source_file = var.source_file
  output_path = "${path.root}/.build/cost_guard.zip"
}

resource "aws_iam_role" "fn" {
  name = "${var.project}-costguard-${var.region}"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "lambda.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy_attachment" "logs" {
  role       = aws_iam_role.fn.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "fn" {
  name = "costguard"
  role = aws_iam_role.fn.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["autoscaling:DescribeAutoScalingGroups", "rds:DescribeDBInstances"], Resource = "*" },
      {
        Effect   = "Allow"
        Action   = "autoscaling:UpdateAutoScalingGroup"
        Resource = "arn:aws:autoscaling:${var.region}:${var.account_id}:autoScalingGroup:*:autoScalingGroupName/${var.asg_name}"
      },
      {
        Effect   = "Allow"
        Action   = ["rds:StopDBInstance", "rds:StartDBInstance"]
        Resource = "arn:aws:rds:${var.region}:${var.account_id}:db:${var.db_id}"
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = "arn:aws:ssm:${var.region}:${var.account_id}:parameter/${var.project}/*"
      },
    ]
  })
}

resource "aws_lambda_function" "fn" {
  function_name    = "${var.project}-cost-guard"
  role             = aws_iam_role.fn.arn
  runtime          = "python3.13"
  handler          = "cost_guard.handler"
  filename         = data.archive_file.fn.output_path
  source_code_hash = data.archive_file.fn.output_base64sha256
  timeout          = 60

  environment {
    variables = {
      ASG_NAME = var.asg_name
      DB_ID    = var.db_id
      PARAM    = "/${var.project}/asg_size"
    }
  }
}

# EventBridge cron is UTC. IST = UTC + 5:30
locals {
  schedules = {
    stop  = "cron(30 14 * * ? *)"
    start = "cron(30 3 * * ? *)"
  }
}

resource "aws_cloudwatch_event_rule" "this" {
  for_each            = local.schedules
  name                = "${var.project}-${each.key}"
  schedule_expression = each.value
  state               = var.enabled ? "ENABLED" : "DISABLED"
}

resource "aws_cloudwatch_event_target" "this" {
  for_each = local.schedules
  rule     = aws_cloudwatch_event_rule.this[each.key].name
  arn      = aws_lambda_function.fn.arn
  input    = jsonencode({ action = each.key })
}

resource "aws_lambda_permission" "events" {
  for_each      = local.schedules
  statement_id  = "events-${each.key}"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.fn.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.this[each.key].arn
}
