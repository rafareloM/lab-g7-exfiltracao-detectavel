terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
  }
}

provider "aws" {
  region = var.region
  # Credenciais vem do AWS Academy Learner Lab (AWS Details -> AWS CLI).
  # NAO coloque chaves aqui. Configure ~/.aws/credentials ou variaveis de ambiente
  # (AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN).
  default_tags {
    tags = {
      Project = "lab-sec-g7"
      Course  = "Seguranca-em-Rede-CESAR"
      Managed = "terraform"
    }
  }
}
