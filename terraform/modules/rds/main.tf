variable "project" { type = string }
variable "subnet_ids" { type = list(string) }
variable "sg_id" { type = string }
variable "instance_class" { type = string }
variable "backup_retention" { type = number }
variable "db_secret_id" { type = string }

resource "random_password" "db" {
  length  = 24
  special = false
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.project}-db"
  subnet_ids = var.subnet_ids
}

resource "aws_db_instance" "this" {
  identifier              = "${var.project}-primary"
  engine                  = "mysql"
  engine_version          = "8.4"
  instance_class          = var.instance_class
  allocated_storage       = 20
  storage_type            = "gp3"
  storage_encrypted       = true
  db_name                 = "selfheal"
  username                = "admin"
  password                = random_password.db.result
  db_subnet_group_name    = aws_db_subnet_group.this.name
  vpc_security_group_ids  = [var.sg_id]
  publicly_accessible     = false
  backup_retention_period = var.backup_retention
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id = var.db_secret_id
  secret_string = jsonencode({
    host     = aws_db_instance.this.address
    username = aws_db_instance.this.username
    password = random_password.db.result
    dbname   = "selfheal"
  })
}

output "address" {
  value      = aws_db_instance.this.address
  depends_on = [aws_secretsmanager_secret_version.db]
}
output "db_identifier" { value = aws_db_instance.this.identifier }
