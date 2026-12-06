# AWS Control Tower Account Factory for Terraform (AFT), deployed from the official
# module. Pin `source` to a released tag and upgrade deliberately: read the AFT release
# notes, bump the ref, plan, apply. aft_framework_repo_git_ref must match the ref so the
# Lambda and CodeBuild code AFT deploys is the same version as the module.
module "aft" {
  source = "github.com/aws-ia/terraform-aws-control_tower_account_factory?ref=1.24.0"

  aft_framework_repo_git_ref = "1.24.0"

  ct_management_account_id    = var.ct_management_account_id
  log_archive_account_id      = var.log_archive_account_id
  audit_account_id            = var.audit_account_id
  aft_management_account_id   = var.aft_management_account_id
  ct_home_region              = var.ct_home_region
  tf_backend_secondary_region = var.tf_backend_secondary_region

  # GitHub through an AWS CodeConnections connection. After the first apply, open
  # Developer Tools > Settings > Connections in the AFT management account and finish
  # the pending connection; the pipelines fail until then.
  vcs_provider                                    = "github"
  account_request_repo_name                       = "${var.github_owner}/${var.repository_names.account_request}"
  account_request_repo_branch                     = var.repository_branch
  global_customizations_repo_name                 = "${var.github_owner}/${var.repository_names.global_customizations}"
  global_customizations_repo_branch               = var.repository_branch
  account_customizations_repo_name                = "${var.github_owner}/${var.repository_names.account_customizations}"
  account_customizations_repo_branch              = var.repository_branch
  account_provisioning_customizations_repo_name   = "${var.github_owner}/${var.repository_names.account_provisioning_customizations}"
  account_provisioning_customizations_repo_branch = var.repository_branch

  terraform_distribution = "oss"
  terraform_version      = var.terraform_version

  account_vending_method = var.account_vending_method

  aft_feature_cloudtrail_data_events                     = var.features.cloudtrail_data_events
  aft_feature_enterprise_support                         = var.features.enterprise_support
  aft_feature_delete_default_vpcs_enabled                = var.features.delete_default_vpcs
  aft_feature_delete_vended_account_default_vpcs_enabled = var.features.delete_vended_account_default_vpcs
  aft_metrics_reporting                                  = var.features.metrics_reporting
  aft_enable_vpc                                         = var.features.aft_vpc
  aft_vpc_endpoints                                      = var.features.aft_vpc_endpoints
  cloudwatch_log_group_retention                         = var.features.cloudwatch_log_group_retention
  cloudwatch_log_group_enable_cmk_encryption             = var.features.cloudwatch_log_group_enable_cmk
  sns_topic_enable_cmk_encryption                        = var.features.sns_topic_enable_cmk
  maximum_concurrent_customizations                      = var.features.maximum_concurrent_customizations
  concurrent_account_factory_actions                     = var.features.concurrent_account_factory_actions
  backup_recovery_point_retention                        = var.features.backup_recovery_point_retention_days
  log_archive_bucket_object_expiration_days              = var.features.log_archive_bucket_expiration_days
  aft_customization_triggers                             = var.features.customization_triggers_on_account_move ? ["account_move"] : []

  tags = var.tags
}
