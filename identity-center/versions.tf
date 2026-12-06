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

# Credentials: the account that administers IAM Identity Center (the management account,
# or the delegated administrator when permission sets are not assigned to the management account).
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(var.tags, { "managed-by" = "aws-account-factory" })
  }
}
