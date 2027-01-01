variable "project" { type = string }
variable "vpc_id" { type = string }
variable "my_ip" { type = string }

resource "aws_security_group" "sg" {
  for_each    = toset(["alb", "app", "rds", "ops", "dbdown"])
  name        = "${var.project}-${each.key}"
  description = "${var.project} ${each.key}"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.project}-${each.key}" }
}

locals {
  id = { for k, v in aws_security_group.sg : k => v.id }

  sg_rules = {
    app_from_alb  = { to = "app", from = "alb", port = 8000 }
    app_from_ops  = { to = "app", from = "ops", port = 8000 }
    node_from_ops = { to = "app", from = "ops", port = 9100 }
    ssh_from_ops  = { to = "app", from = "ops", port = 22 }
    rds_from_app  = { to = "rds", from = "app", port = 3306 }
    rds_from_ops  = { to = "rds", from = "ops", port = 3306 }
  }
}

resource "aws_vpc_security_group_ingress_rule" "internal" {
  for_each                     = local.sg_rules
  security_group_id            = local.id[each.value.to]
  referenced_security_group_id = local.id[each.value.from]
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = local.id["alb"]
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "ops_admin" {
  for_each          = toset(["22", "8080", "3000", "9090"])
  security_group_id = local.id["ops"]
  cidr_ipv4         = var.my_ip
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each          = toset(["alb", "app", "ops"])
  security_group_id = local.id[each.key]
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

output "alb_sg_id" { value = local.id["alb"] }
output "app_sg_id" { value = local.id["app"] }
output "rds_sg_id" { value = local.id["rds"] }
# No rules at all. The DR drill attaches it to the primary DB to simulate an outage.
output "dbdown_sg_id" { value = local.id["dbdown"] }
output "ops_sg_id" { value = local.id["ops"] }
