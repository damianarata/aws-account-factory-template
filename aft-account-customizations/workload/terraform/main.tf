# Customization for Workloads/Prod and Workloads/NonProd accounts. Starts with a cost budget; the next step is a spoke VPC attached to the hub (modules/spoke-vpc of aws-network-hub-template).
#
# AFT runs this with HashiCorp Terraform in every account whose request sets
# account_customizations_name = "workload". *.tfvars files are not read by AFT, so settings
# live in locals.

data "aws_ssm_parameter" "environment" {
  # Custom field written by AFT from the account request (custom_fields.environment).
  name = "/aft/account-request/custom-fields/environment"
}

locals {
  monthly_budget_usd = 2000
  budget_emails      = ["aws-billing@example.com"]
}

resource "aws_budgets_budget" "monthly" {
  name         = "monthly-${nonsensitive(data.aws_ssm_parameter.environment.value)}"
  budget_type  = "COST"
  limit_amount = tostring(local.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = local.budget_emails
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = local.budget_emails
  }
}
