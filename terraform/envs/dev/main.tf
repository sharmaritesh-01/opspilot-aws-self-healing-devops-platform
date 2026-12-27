module "vpc" {
  source = "../../modules/vpc"

  name         = "${var.project_name}-${var.environment}"
  vpc_cidr     = "10.0.0.0/16"
  azs          = ["ap-south-1a", "ap-south-1b"]
  public_cidrs = ["10.0.1.0/24", "10.0.2.0/24"]
  app_cidrs    = ["10.0.11.0/24", "10.0.12.0/24"]
  db_cidrs     = ["10.0.21.0/24", "10.0.22.0/24"]
}

module "security_groups" {
  source = "../../modules/security-groups"

  name       = "${var.project_name}-${var.environment}"
  vpc_id     = module.vpc.vpc_id
  my_ip_cidr = var.my_ip_cidr
}

module "ssm_endpoints" {
  source = "../../modules/ssm-endpoints"

  name                  = "${var.project_name}-${var.environment}"
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = [module.vpc.app_subnet_ids[0]]
  app_security_group_id = module.security_groups.app_security_group_id
}

module "ec2" {
  source = "../../modules/ec2"

  name              = "${var.project_name}-${var.environment}"
  vpc_id            = module.vpc.vpc_id
  subnet_id         = module.vpc.app_subnet_ids[0]
  security_group_id = module.security_groups.app_security_group_id
  route_table_id    = module.vpc.app_route_table_id
}
