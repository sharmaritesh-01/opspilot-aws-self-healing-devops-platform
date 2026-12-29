resource "random_password" "db" {
  length  = 20
  special = false
}

resource "aws_db_subnet_group" "db" {
  name       = "selfheal-db"
  subnet_ids = module.vpc.db_subnet_ids
}

resource "aws_db_instance" "db" {
  identifier              = "selfheal-db"
  engine                  = "mysql"
  engine_version          = "8.4"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  username                = "admin"
  password                = random_password.db.result
  db_subnet_group_name    = aws_db_subnet_group.db.name
  vpc_security_group_ids  = [module.security_groups.db_sg_id]
  publicly_accessible     = false
  storage_encrypted       = true
  backup_retention_period = 1
  skip_final_snapshot     = true
}

resource "aws_ssm_parameter" "db" {
  for_each = { host = aws_db_instance.db.address, password = random_password.db.result }
  name     = "/selfheal/db/${each.key}"
  type     = "SecureString"
  value    = each.value
}
