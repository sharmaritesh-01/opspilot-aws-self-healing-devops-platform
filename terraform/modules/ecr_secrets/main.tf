variable "project" { type = string }
variable "ssh_private_key" {
  type      = string
  sensitive = true
}
variable "grafana_password" {
  type      = string
  sensitive = true
}

resource "aws_ecr_repository" "app" {
  name         = "${var.project}-app"
  force_delete = true
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ssm_parameter" "image_tag" {
  name  = "/${var.project}/image_tag"
  type  = "String"
  value = "bootstrap"
  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_secretsmanager_secret" "db" {
  name                    = "${var.project}/db"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret" "ops" {
  name                    = "${var.project}/ops"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "ops" {
  secret_id = aws_secretsmanager_secret.ops.id
  secret_string = jsonencode({
    ssh_private_key  = var.ssh_private_key
    grafana_password = var.grafana_password
  })
}

output "ecr_arn" { value = aws_ecr_repository.app.arn }
output "db_secret_id" { value = aws_secretsmanager_secret.db.id }
