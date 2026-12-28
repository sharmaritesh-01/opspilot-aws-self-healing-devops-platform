resource "aws_iam_role" "scheduler" {
  name = "selfheal-scheduler-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole",
    Principal = { Service = "scheduler.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy" "scheduler" {
  role = aws_iam_role.scheduler.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = ["ec2:StopInstances", "ec2:StartInstances"],
    Resource = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.me.account_id}:instance/${module.ec2.instance_id}" }]
  })
}

variable "stop_cron" { default = "cron(0 23 * * ? *)" }
variable "start_cron" { default = "cron(0 9 * * ? *)" }

resource "aws_scheduler_schedule" "power" {
  for_each = { stop = var.stop_cron, start = var.start_cron }

  name                         = "selfheal-${each.key}"
  schedule_expression          = each.value
  schedule_expression_timezone = "Asia/Kolkata"

  flexible_time_window { mode = "OFF" }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:${each.key}Instances"
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ InstanceIds = [module.ec2.instance_id] })
  }
}
