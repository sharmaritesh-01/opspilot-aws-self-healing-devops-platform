resource "aws_ecr_repository" "this" {
  for_each     = toset(["app", "mysql"])
  name         = "${var.project_name}-${each.key}"
  force_delete = true
}
