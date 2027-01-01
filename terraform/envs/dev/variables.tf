variable "project" {
  type    = string
  default = "selfheal"
}

variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "my_ip_cidr" {
  description = "Your public IP with /32. Leave empty to detect it automatically."
  type        = string
  default     = ""
}

variable "alert_email" {
  description = "Email for the monthly budget alert. Leave empty to skip the budget."
  type        = string
  default     = ""
}

variable "budget_limit_usd" {
  type    = number
  default = 30
}

variable "app_instance_type" {
  type    = string
  default = "t3.micro"
}

variable "ops_instance_type" {
  description = "Jenkins, Prometheus and Grafana need about 4 GB of RAM."
  type        = string
  default     = "t3.medium"
}

variable "db_instance_class" {
  type    = string
  default = "db.t3.micro"
}

variable "db_backup_retention" {
  description = "Days. Must be at least 1 for read replicas. AWS Free plan accounts may need 1."
  type        = number
  default     = 7
}

variable "enable_cost_schedule" {
  description = "Stop dev at 8 PM IST and start it at 9 AM IST."
  type        = bool
  default     = true
}
