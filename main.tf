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
    profile        = "admin"
  }
}

provider "aws" {
  region = local.config.aws_region

  # TAGGING OBLIGATORIO: Se aplica a todos los recursos creados por este provider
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
# Crea los repositorios definidos en la lista del JSON
resource "aws_ecr_repository" "repos" {
  for_each = toset(local.config.ecr_repositories)
  name     = each.key

  # Optimizacion de costos: borrado forzado al destruir para no dejar basura
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# --- RECURSOS DE COMPUTO ---
# Crea la instancia EC2 para el servidor basada en la config del JSON
resource "aws_instance" "server" {
  count         = contains(keys(local.config.compute), "server_instance") ? 1 : 0
  ami           = "ami-0c101f26f147fa7fd" # Amazon Linux 2023 en us-east-1 (Free Tier)
  instance_type = local.config.compute.server_instance.type

  tags = {
    Name = local.config.compute.server_instance.name
  }

  # TODO: Agregar Security Group y Key Pair en pasos posteriores
}
