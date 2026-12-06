variable "aws_region" {
  description = "Control Tower home Region. The state bucket is created here."
  type        = string
  default     = "us-east-1"
}

variable "github_owner" {
  description = "GitHub organization or user that owns the instance repository."
  type        = string
}

variable "factory_repository" {
  description = "Name of the instance repository created from this template."
  type        = string
  default     = "aws-account-factory"
}

variable "default_branch" {
  type    = string
  default = "main"
}

variable "apply_environment" {
  description = "GitHub environment, with required reviewers, whose jobs may assume the apply role."
  type        = string
  default     = "management"
}

variable "plan_environment" {
  description = "GitHub environment, restricted to the default branch, used to plan before an apply."
  type        = string
  default     = "management-plan"
}

variable "state_bucket_prefix" {
  type    = string
  default = "account-factory-tfstate"
}

variable "apply_role_name" {
  type    = string
  default = "account-factory-apply"
}

variable "plan_role_name" {
  type    = string
  default = "account-factory-plan"
}

variable "create_oidc_provider" {
  description = "Set to false when the account already has the GitHub OIDC provider."
  type        = bool
  default     = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
