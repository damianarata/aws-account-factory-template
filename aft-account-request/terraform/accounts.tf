# One entry per account. AFT reads this repository in its ct-aft-account-request
# pipeline: each module call writes an item to the aft-request DynamoDB table, and AFT
# creates or updates the account, then runs global and account customizations.
#
# ManagedOrganizationalUnit: the OU name for top-level OUs, "Name (ou-xxxx-xxxxxxxx)"
# for nested OUs. Take the values from the organization root output
# `aft_managed_organizational_units`.
#
# Log Archive and Audit (Security OU) are created by the Control Tower landing zone,
# and the AFT management account is created before AFT is deployed: none of them is
# requested here.
#
# Every email, name and OU id below is a placeholder.

locals {
  sso_user = {
    SSOUserEmail     = "aws-platform@example.com"
    SSOUserFirstName = "Platform"
    SSOUserLastName  = "Team"
  }

  default_tags = {
    "managed-by" = "aft"
    "owner"      = "platform-team"
  }

  accounts = {
    # --- Infrastructure OU ---------------------------------------------------------
    network = {
      email          = "aws+network@example.com"
      ou             = "Infrastructure"
      customizations = "network"
      tags           = { environment = "shared", "cost-center" = "platform" }
      reason         = "Central networking hub: Transit Gateway, IPAM, egress, Route 53 Resolver"
    }
    shared-services = {
      email          = "aws+shared-services@example.com"
      ou             = "Infrastructure"
      customizations = "shared-services"
      tags           = { environment = "shared", "cost-center" = "platform" }
      reason         = "Shared tooling: CI/CD runners, artifact registries, directory services"
    }

    # --- Workloads OU (nested Prod / NonProd) --------------------------------------
    payments-prod = {
      email          = "aws+payments-prod@example.com"
      ou             = "Prod (ou-xxxx-11111111)"
      customizations = "workload"
      tags           = { environment = "prod", "cost-center" = "payments" }
      reason         = "Production account for the payments workload"
    }
    payments-nonprod = {
      email          = "aws+payments-nonprod@example.com"
      ou             = "NonProd (ou-xxxx-22222222)"
      customizations = "workload"
      tags           = { environment = "nonprod", "cost-center" = "payments" }
      reason         = "Non-production account for the payments workload"
    }

    # --- Sandbox OU ----------------------------------------------------------------
    sandbox-team-a = {
      email          = "aws+sandbox-team-a@example.com"
      ou             = "Sandbox"
      customizations = "sandbox"
      tags           = { environment = "sandbox", "cost-center" = "team-a" }
      reason         = "Experimentation account, isolated from the corporate network"
    }
  }
}

module "account" {
  source   = "./modules/aft-account-request"
  for_each = local.accounts

  control_tower_parameters = merge(local.sso_user, {
    AccountEmail              = each.value.email
    AccountName               = each.key
    ManagedOrganizationalUnit = each.value.ou
  })

  account_tags = merge(local.default_tags, each.value.tags)

  change_management_parameters = {
    change_requested_by = "platform-team"
    change_reason       = each.value.reason
  }

  custom_fields = {
    # Read in customizations through the SSM parameters AFT writes under
    # /aft/account-request/custom-fields/ in the vended account.
    environment = each.value.tags.environment
  }

  account_customizations_name = each.value.customizations
}
