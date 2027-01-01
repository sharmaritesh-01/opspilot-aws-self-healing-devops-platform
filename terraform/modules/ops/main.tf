variable "project" { type = string }
variable "region" { type = string }
variable "subnet_id" { type = string }
variable "sg_id" { type = string }
variable "instance_profile" { type = string }
variable "ami_id" { type = string }
variable "instance_type" { type = string }
variable "key_name" { type = string }
variable "registry" { type = string }
variable "alb_dns" { type = string }
variable "bucket" { type = string }
variable "target_group_arn" { type = string }

resource "aws_instance" "ops" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.sg_id]
  iam_instance_profile   = var.instance_profile
  key_name               = var.key_name

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    project  = var.project
    region   = var.region
    registry = var.registry
    alb_dns  = var.alb_dns
    bucket   = var.bucket
    tg_arn   = var.target_group_arn
  })

  tags = { Name = "${var.project}-ops", Role = "ops" }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_eip" "ops" {
  domain   = "vpc"
  instance = aws_instance.ops.id
  tags     = { Name = "${var.project}-ops" }
}

output "public_ip" { value = aws_eip.ops.public_ip }
