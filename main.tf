terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket         = "universal-clipboard-terraform-state"
    key            = "terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "universal-clipboard-terraform-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = local.config.aws_region

  default_tags {
    tags = {
      Project     = local.config.project_name
      Environment = "PoC"
      ManagedBy   = "Terraform"
    }
  }
}

locals {
  config = jsondecode(file("${path.module}/infra.json"))
}

# --- RECURSOS ECR ---
resource "aws_ecr_repository" "repos" {
  for_each = toset(local.config.ecr_repositories)
  name     = each.key
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# --- SEGURIDAD (Network) ---
resource "aws_security_group" "server_sg" {
  name        = "${local.config.project_name}-sg"
  description = "Permitir trafico para UC Server"

  ingress {
    description = "WebSocket Port"
    from_port   = local.config.compute.server_instance.port
    to_port     = local.config.compute.server_instance.port
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- IAM (Para SSM y ECR) ---
resource "aws_iam_role" "ec2_role" {
  name = "${local.config.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_policy" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Politica adicional para que la EC2 pueda hacer pull de ECR
resource "aws_iam_role_policy_attachment" "ecr_policy" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${local.config.project_name}-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

# --- COMPUTO ---
resource "aws_instance" "server" {
  count         = contains(keys(local.config.compute), "server_instance") ? 1 : 0
  ami           = "ami-0c101f26f147fa7fd" # Amazon Linux 2023
  instance_type = local.config.compute.server_instance.type
  
  vpc_security_group_ids = [aws_security_group.server_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y docker
              systemctl start docker
              systemctl enable docker
              usermod -a -G docker ec2-user
              EOF

  tags = {
    Name = local.config.compute.server_instance.name
  }
}

# --- WEB APP (S3 + CloudFront) ---
resource "aws_s3_bucket" "webapp" {
  count  = local.config.web_app.enabled ? 1 : 0
  bucket = local.config.web_app.bucket_name
  force_destroy = true
}

resource "aws_cloudfront_origin_access_control" "default" {
  count                             = local.config.web_app.enabled ? 1 : 0
  name                              = "OAC ${local.config.web_app.bucket_name}"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "s3_distribution" {
  count = local.config.web_app.enabled ? 1 : 0

  origin {
    domain_name              = aws_s3_bucket.webapp[0].bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.default[0].id
    origin_id                = "S3-${aws_s3_bucket.webapp[0].bucket}"
  }

  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "S3-${aws_s3_bucket.webapp[0].bucket}"

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}
