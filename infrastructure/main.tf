data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}


resource "random_id" "bucket_id" {
  byte_length = 4
}

resource "aws_s3_bucket" "lab_bucket" {
  bucket        = "ssrf-lab-${random_id.bucket_id.hex}"
  force_destroy = true
}

resource "aws_s3_object" "test_file" {
  bucket  = aws_s3_bucket.lab_bucket.id
  key     = "test-object.txt"
  content = "This is a test object for the SSRF lab."
}

# Security Group
resource "aws_security_group" "lab_sg" {
  name        = "ssrf-lab-sg-${random_id.bucket_id.hex}"
  description = "SSH and app/proxy ports allowed only from your IP"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  ingress {
    description = "App port"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  ingress {
    description = "Proxy port"
    from_port   = 3001
    to_port     = 3001
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# IAM Role for EC2 (narrow S3 read-only)
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lab_role" {
  name               = "ssrf-lab-role-${random_id.bucket_id.hex}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

data "aws_iam_policy_document" "read_bucket_policy" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.lab_bucket.arn]
  }

  statement {
    actions = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.lab_bucket.arn}/*"]
  }
}

resource "aws_iam_policy" "lab_bucket_policy" {
  name   = "ssrf-lab-s3-read-${random_id.bucket_id.hex}"
  policy = data.aws_iam_policy_document.read_bucket_policy.json
}

resource "aws_iam_role_policy_attachment" "attach_policy" {
  role       = aws_iam_role.lab_role.name
  policy_arn = aws_iam_policy.lab_bucket_policy.arn
}

resource "aws_iam_instance_profile" "lab_profile" {
  name = "ssrf-lab-profile-${random_id.bucket_id.hex}"
  role = aws_iam_role.lab_role.name
}

resource "aws_instance" "app_host" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  subnet_id              = tolist(data.aws_subnets.default.ids)[0]
  vpc_security_group_ids = [aws_security_group.lab_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.lab_profile.name
  metadata_options {
    http_tokens               = var.imds_http_tokens   
    http_endpoint             = var.imds_http_endpoint
    http_put_response_hop_limit = var.imds_hop_limit
  }
  tags = {
    Name = "ssrf-lab-app-host"
  }
}

variable "ami_id" {
  type        = string
  description = "AMI ID (Amazon Linux 2 recommended)"
  default     = "ami-077b630ef539aa0b5"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t2.micro"
}

variable "imds_http_tokens" {
  description = "Set 'required' to enforce IMDSv2, 'optional' to allow IMDSv1 (for short-lived demo only)"
  type        = string
  default     = "required" 
}
variable "imds_http_endpoint" {
  description = "Enable or disable the instance metadata endpoint"
  type        = string
  default     = "enabled"
}
variable "imds_hop_limit" {
  description = "IMDS HTTP PUT response hop limit"
  type        = number
  default     = 2
}