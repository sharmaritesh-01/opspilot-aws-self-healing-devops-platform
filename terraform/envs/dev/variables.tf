variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "project_name" {
  type    = string
  default = "selfheal"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "my_ip_cidr" { type = string }
