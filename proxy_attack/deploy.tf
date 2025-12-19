terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
}

data "terraform_remote_state" "infra" {
  backend = "local"
  config = {
    path = "../infrastructure/terraform.tfstate"
  }
}

variable "region" {
  type    = string
  default = "us-east-2"
}

variable "ami_id" {
  type    = string
  default = "ami-077b630ef539aa0b5"
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "key_name" {
  type = string
}

resource "aws_instance" "proxy" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = data.terraform_remote_state.infra.outputs.subnet_id
  vpc_security_group_ids = [data.terraform_remote_state.infra.outputs.security_group_id]

  tags = {
    Name = "ssrf-lab-proxy"
  }
}

output "proxy_public_ip" {
  value = aws_instance.proxy.public_ip
}
