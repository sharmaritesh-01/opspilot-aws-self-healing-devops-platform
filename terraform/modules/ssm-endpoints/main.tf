# Reads the current region
data "aws_region" "current" {}

resource "aws_security_group" "endpoints" {
  name   = "${var.name}-endpoints-sg"
  vpc_id = var.vpc_id
}

# Endpoints accept HTTPS from the app
resource "aws_vpc_security_group_ingress_rule" "from_app" {
  security_group_id            = aws_security_group.endpoints.id
  referenced_security_group_id = var.app_security_group_id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
}

# App may send HTTPS to the endpoints
resource "aws_vpc_security_group_egress_rule" "app_to_endpoints" {
  security_group_id            = var.app_security_group_id
  referenced_security_group_id = aws_security_group.endpoints.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
}

# Private connections to the SSM services
resource "aws_vpc_endpoint" "ssm" {
  for_each = toset(["ssm", "ssmmessages", "ec2messages", "ecr.api", "ecr.dkr"])

  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.subnet_ids
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
  tags                = { Name = "${var.name}-${each.key}" }
}
