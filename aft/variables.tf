variable "ct_management_account_id" {
  type = string
}

variable "log_archive_account_id" {
  type = string
}

variable "audit_account_id" {
  type = string
}

variable "aft_management_account_id" {
  description = "Dedicated AFT management account, created beforehand in its own OU (for example Infrastructure/AFT-Management)."
  type        = string
}

variable "ct_home_region" {
  type    = string
  default = "us-east-1"
}

variable "tf_backend_secondary_region" {
  description = "Secondary Region for AFT's own state replication."
  type        = string
  default     = "us-west-2"
}

variable "github_owner" {
  description = "Owner of the four AFT repositories."
  type        = string
}

variable "repository_names" {
  description = "Names of the four repositories AFT pipelines read (split from this template, see scripts/split-aft-repos.sh)."
  type = object({
    account_request                     = optional(string, "aft-account-request")
    global_customizations               = optional(string, "aft-global-customizations")
    account_customizations              = optional(string, "aft-account-customizations")
    account_provisioning_customizations = optional(string, "aft-account-provisioning-customizations")
  })
  default = {}
}

variable "repository_branch" {
  type    = string
  default = "main"
}

variable "terraform_version" {
  description = <<-EOT
    Terraform version AFT's CodeBuild jobs download to run the four repositories. AFT
    runs HashiCorp Terraform there, not OpenTofu: keep customizations compatible with it.
  EOT
  type        = string
  default     = "1.10.5"
}

variable "account_vending_method" {
  description = "service_catalog (default AFT behaviour) or organizations (AWS Organizations + Control Tower auto-enrollment)."
  type        = string
  default     = "service_catalog"
}

variable "features" {
  type = object({
    cloudtrail_data_events                 = optional(bool, false)
    enterprise_support                     = optional(bool, false)
    delete_default_vpcs                    = optional(bool, true)
    delete_vended_account_default_vpcs     = optional(bool, false) # organizations vending method only
    metrics_reporting                      = optional(bool, false)
    aft_vpc                                = optional(bool, true)
    aft_vpc_endpoints                      = optional(bool, true)
    cloudwatch_log_group_retention         = optional(string, "365")
    cloudwatch_log_group_enable_cmk        = optional(bool, true)
    sns_topic_enable_cmk                   = optional(bool, true)
    maximum_concurrent_customizations      = optional(number, 5)
    concurrent_account_factory_actions     = optional(number, 5)
    backup_recovery_point_retention_days   = optional(number, 90)
    log_archive_bucket_expiration_days     = optional(number, 365)
    customization_triggers_on_account_move = optional(bool, false)
  })
  default = {}
}

variable "tags" {
  type    = map(string)
  default = { "managed-by" = "aws-account-factory" }
}
