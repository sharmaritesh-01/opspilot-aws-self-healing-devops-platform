variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC where security groups will be created"
  type        = string
}

variable "allowed_client_cidr" {
  description = "Public IP CIDR allowed to access the application load balancer"
  type        = string
  default     = "103.161.231.197/32"
}

variable "app_port" {
  description = "Port on which the application listens"
  type        = number
  default     = 8000
}

variable "db_port" {
  description = "MySQL database port"
  type        = number
  default     = 3306
}
