data "aws_ssoadmin_instances" "this" {}

data "aws_organizations_organization" "this" {}

locals {
  instance_arn      = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)
  root_id           = data.aws_organizations_organization.this.roots[0].id
}

# --- Groups ----------------------------------------------------------------------

resource "aws_identitystore_group" "this" {
  for_each = var.create_groups ? var.groups : {}

  identity_store_id = local.identity_store_id
  display_name      = each.key
  description       = each.value
}

data "aws_identitystore_group" "this" {
  for_each = var.create_groups ? {} : var.groups

  identity_store_id = local.identity_store_id

  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = each.key
    }
  }
}

locals {
  group_ids = var.create_groups ? { for k, g in aws_identitystore_group.this : k => g.group_id } : { for k, g in data.aws_identitystore_group.this : k => g.group_id }
}

# --- Permission sets -------------------------------------------------------------

resource "aws_ssoadmin_permission_set" "this" {
  for_each = var.permission_sets

  name             = each.key
  description      = each.value.description
  instance_arn     = local.instance_arn
  session_duration = each.value.session_duration
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  for_each = merge([
    for ps, cfg in var.permission_sets : { for arn in cfg.managed_policy_arns : "${ps}|${arn}" => { ps = ps, arn = arn } }
  ]...)

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.ps].arn
  managed_policy_arn = each.value.arn
}

resource "aws_ssoadmin_permission_set_inline_policy" "this" {
  for_each = { for ps, cfg in var.permission_sets : ps => cfg.inline_policy if cfg.inline_policy != null }

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.key].arn
  inline_policy      = each.value
}

# --- OU paths to accounts --------------------------------------------------------

locals {
  ou_paths       = toset(flatten([for a in var.assignments : a.ous]))
  nested_parents = toset([for p in local.ou_paths : split("/", p)[0] if length(split("/", p)) == 2])
}

data "aws_organizations_organizational_units" "root" {
  parent_id = local.root_id
}

locals {
  top_level_ou_ids = { for c in data.aws_organizations_organizational_units.root.children : c.name => c.id }
}

data "aws_organizations_organizational_units" "nested" {
  for_each = local.nested_parents

  parent_id = local.top_level_ou_ids[each.value]
}

locals {
  ou_path_ids = merge(
    local.top_level_ou_ids,
    merge([
      for parent, d in data.aws_organizations_organizational_units.nested : { for c in d.children : "${parent}/${c.name}" => c.id }
    ]...),
  )
}

data "aws_organizations_organizational_unit_descendant_accounts" "this" {
  for_each = local.ou_paths

  parent_id = local.ou_path_ids[each.value]
}

locals {
  ou_accounts = {
    for path, d in data.aws_organizations_organizational_unit_descendant_accounts.this :
    path => [for acct in d.accounts : acct.id if acct.state == "ACTIVE"]
  }

  assignments = merge([
    for a in var.assignments : {
      for account in distinct(concat(a.accounts, flatten([for p in a.ous : local.ou_accounts[p]]))) :
      "${a.group}|${a.permission_set}|${account}" => {
        group          = a.group
        permission_set = a.permission_set
        account        = account
      }
    }
  ]...)
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each = local.assignments

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  principal_type     = "GROUP"
  principal_id       = local.group_ids[each.value.group]
  target_type        = "AWS_ACCOUNT"
  target_id          = each.value.account

  depends_on = [
    aws_ssoadmin_managed_policy_attachment.this,
    aws_ssoadmin_permission_set_inline_policy.this,
  ]
}
