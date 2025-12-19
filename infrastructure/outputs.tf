output "app_host_public_ip" {
  value = aws_instance.app_host.public_ip
  description = "Public IP of the app host EC2"
}

output "lab_bucket" {
  value = aws_s3_bucket.lab_bucket.bucket
  description = "S3 bucket name for the lab"
}

output "iam_role_name" {
  value = aws_iam_role.lab_role.name
  description = "IAM role name attached to instances"
}

output "subnet_id" {
  value = data.aws_subnets.default.ids[0]
}


output "security_group_id" {
  value = aws_security_group.lab_sg.id
  description = "Security group id"
}

output "instance_profile_name" {
  value = aws_iam_instance_profile.lab_profile.name
}
