terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }

  backend "s3" {}
}

# The AFT module configures its own providers (ct_management, aft_management, audit,
# log_archive, ...). It expects the caller's credentials to be an administrator in the
# Control Tower management account and assumes AWSControlTowerExecution elsewhere.
