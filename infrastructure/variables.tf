variable "region" {
  description = "AWS region to deploy into"
  default     = "us-east-2"
}

variable "key_name" {
  description = "Existing EC2 key pair name (must exist in your account)"
  type        = string
}

variable "my_ip" {
  description = "Your public IP in CIDR format, e.g., 1.2.3.4/32"
  type        = string
}
