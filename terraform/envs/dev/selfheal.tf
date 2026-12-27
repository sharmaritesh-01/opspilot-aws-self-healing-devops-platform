data "aws_caller_identity" "me" {}

data "archive_file" "heal" {
  type        = "zip"
  source_file = "${path.module}/../../../lambdas/auto_remediate.py"
  output_path = "${path.module}/.terraform/heal.zip"
}

# Log of every automatic fix
resource "aws_dynamodb_table" "actions" {
  name         = "selfheal-actions"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

resource "aws_iam_role" "heal" {
  name = "selfheal-lambda-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "heal_logs" {
  role       = aws_iam_role.heal.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Only what the function needs
resource "aws_iam_role_policy" "heal" {
  name = "selfheal-actions"
  role = aws_iam_role.heal.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "ssm:SendCommand"
        Resource = [
          "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.me.account_id}:instance/${module.ec2.instance_id}",
          "arn:aws:ssm:${var.aws_region}::document/AWS-RunShellScript"
        ]
      },
      {
        Effect   = "Allow"
        Action   = "dynamodb:PutItem"
        Resource = aws_dynamodb_table.actions.arn
      }
    ]
  })
}

resource "aws_lambda_function" "heal" {
  function_name    = "selfheal-remediate"
  role             = aws_iam_role.heal.arn
  runtime          = "python3.13"
  handler          = "auto_remediate.handler"
  filename         = data.archive_file.heal.output_path
  source_code_hash = data.archive_file.heal.output_base64sha256

  environment {
    variables = {
      INSTANCE_ID = module.ec2.instance_id
      TABLE       = aws_dynamodb_table.actions.name
    }
  }

  depends_on = [aws_iam_role_policy.heal]
}

resource "aws_cloudwatch_metric_alarm" "unhealthy" {
  alarm_name          = "selfheal-app-unhealthy"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"

  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.app.arn_suffix
  }
}

resource "aws_cloudwatch_event_rule" "unhealthy" {
  name = "selfheal-app-unhealthy"
  event_pattern = jsonencode({
    source      = ["aws.cloudwatch"]
    detail-type = ["CloudWatch Alarm State Change"]
    resources   = [aws_cloudwatch_metric_alarm.unhealthy.arn]
    detail      = { state = { value = ["ALARM"] } }
  })
}

resource "aws_cloudwatch_event_target" "heal" {
  rule = aws_cloudwatch_event_rule.unhealthy.name
  arn  = aws_lambda_function.heal.arn
}

resource "aws_lambda_permission" "events" {
  statement_id  = "AllowEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.heal.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.unhealthy.arn
}
