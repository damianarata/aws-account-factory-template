# AFT renders backend.tf and aft-providers.tf from the *.jinja files at run time and
# runs this root with HashiCorp Terraform (var.terraform_version of the aft/ root) in
# every account it vends, with AWSAFTExecution in the target account.
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }
}
