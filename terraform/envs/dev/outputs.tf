output "app_url" {
  value = "http://${module.alb_asg.alb_dns}"
}

output "ssh_to_ops" {
  value = "ssh -i selfheal-key.pem ubuntu@${module.ops.public_ip}"
}

output "jenkins_url" {
  value = "http://${module.ops.public_ip}:8080"
}

output "grafana_url" {
  value = "http://${module.ops.public_ip}:3000"
}

output "prometheus_url" {
  value = "http://${module.ops.public_ip}:9090"
}

output "grafana_password" {
  value     = random_password.grafana.result
  sensitive = true
}

output "rds_endpoint" {
  value = module.rds.address
}

output "dbdown_sg_id" {
  value = module.security.dbdown_sg_id
}

output "ecr_registry" {
  value = local.registry
}
