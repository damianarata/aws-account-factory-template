terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {}
}

# Credentials: the Control Tower management account (account-factory-apply or -plan role).
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(var.tags, { "managed-by" = "aws-account-factory" })
  }
}
