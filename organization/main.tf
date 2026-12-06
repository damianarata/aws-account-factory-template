data "aws_organizations_organization" "this" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

locals {
  root_id   = data.aws_organizations_organization.this.roots[0].id
  partition = data.aws_partition.current.partition

  top_level = { for k, ou in var.organizational_units : k => ou if ou.parent == null }
  nested    = { for k, ou in var.organizational_units : k => ou if ou.parent != null }

  existing_top_level = { for k, ou in local.top_level : k => ou if ou.existing }
  created_top_level  = { for k, ou in local.top_level : k => ou if !ou.existing }
  existing_nested    = { for k, ou in local.nested : k => ou if ou.existing }
  created_nested     = { for k, ou in local.nested : k => ou if !ou.existing }
}

# --- Organizational units --------------------------------------------------------

data "aws_organizations_organizational_units" "root" {
  parent_id = local.root_id
}

data "aws_organizations_organizational_units" "children" {
  for_each = toset([for ou in local.existing_nested : ou.parent])

  parent_id = local.ou_ids[each.value]
}

resource "aws_organizations_organizational_unit" "top_level" {
  for_each = local.created_top_level

  name      = each.value.name
  parent_id = local.root_id
}

resource "aws_organizations_organizational_unit" "nested" {
  for_each = local.created_nested

  name      = each.value.name
  parent_id = local.top_level_ids[each.value.parent]
}

locals {
  root_children = { for c in data.aws_organizations_organizational_units.root.children : c.name => c }

  top_level_ids = merge(
    { for k, ou in local.existing_top_level : k => local.root_children[ou.name].id },
    { for k, ou in aws_organizations_organizational_unit.top_level : k => ou.id },
  )

  top_level_arns = merge(
    { for k, ou in local.existing_top_level : k => local.root_children[ou.name].arn },
    { for k, ou in aws_organizations_organizational_unit.top_level : k => ou.arn },
  )

  # Only used to resolve existing nested OUs, which need their parent's id.
  ou_ids = local.top_level_ids

  nested_ids = merge(
    { for k, ou in local.existing_nested : k => one([for c in data.aws_organizations_organizational_units.children[ou.parent].children : c.id if c.name == ou.name]) },
    { for k, ou in aws_organizations_organizational_unit.nested : k => ou.id },
  )

  nested_arns = merge(
    { for k, ou in local.existing_nested : k => one([for c in data.aws_organizations_organizational_units.children[ou.parent].children : c.arn if c.name == ou.name]) },
    { for k, ou in aws_organizations_organizational_unit.nested : k => ou.arn },
  )

  all_ids  = merge(local.top_level_ids, local.nested_ids)
  all_arns = merge(local.top_level_arns, local.nested_arns)
}

# --- Control Tower registration --------------------------------------------------
# Enabling AWSControlTowerBaseline on an OU registers it, so Control Tower enrolls the
# accounts AFT vends into it. Parents must be registered before their children.

locals {
  baseline_arn = "arn:${local.partition}:controltower:${data.aws_region.current.region}::baseline/17BSJV3IGJ2QSGA2"
  baseline_parameters = var.control_tower.identity_center_enabled_baseline_arn == null ? [] : [{
    key   = "IdentityCenterEnabledBaselineArn"
    value = var.control_tower.identity_center_enabled_baseline_arn
  }]

  register_top_level = var.control_tower.register_ous ? { for k, ou in local.created_top_level : k => ou if ou.register } : {}
  register_nested    = var.control_tower.register_ous ? { for k, ou in local.created_nested : k => ou if ou.register } : {}
}

resource "aws_controltower_baseline" "top_level" {
  for_each = local.register_top_level

  baseline_identifier = local.baseline_arn
  baseline_version    = var.control_tower.baseline_version
  target_identifier   = aws_organizations_organizational_unit.top_level[each.key].arn

  dynamic "parameters" {
    for_each = local.baseline_parameters

    content {
      key   = parameters.value.key
      value = parameters.value.value
    }
  }
}

resource "aws_controltower_baseline" "nested" {
  for_each = local.register_nested

  baseline_identifier = local.baseline_arn
  baseline_version    = var.control_tower.baseline_version
  target_identifier   = aws_organizations_organizational_unit.nested[each.key].arn

  dynamic "parameters" {
    for_each = local.baseline_parameters

    content {
      key   = parameters.value.key
      value = parameters.value.value
    }
  }

  depends_on = [aws_controltower_baseline.top_level]
}

# --- Service control policies ----------------------------------------------------

locals {
  exempt_role_arns = [for name in var.scp_exempt_role_names : "arn:${local.partition}:iam::*:role/${name}"]

  policy_names = toset(flatten([for ou in var.organizational_units : ou.policies]))

  policy_attachments = merge([
    for k, ou in var.organizational_units : {
      for p in ou.policies : "${k}/${p}" => { ou = k, policy = p }
    }
  ]...)
}

resource "aws_organizations_policy" "scp" {
  for_each = local.policy_names

  name        = each.value
  description = "Managed by aws-account-factory (organization/policies/scp/${each.value}.json.tftpl)"
  type        = "SERVICE_CONTROL_POLICY"

  # Decode and re-encode to strip whitespace: SCPs are limited to 5,120 characters.
  content = jsonencode(jsondecode(templatefile("${path.module}/policies/scp/${each.value}.json.tftpl", {
    partition        = local.partition
    exempt_role_arns = local.exempt_role_arns
    allowed_regions  = var.allowed_regions
  })))
}

resource "aws_organizations_policy_attachment" "scp" {
  for_each = local.policy_attachments

  policy_id = aws_organizations_policy.scp[each.value.policy].id
  target_id = local.all_ids[each.value.ou]

  # Attach after registration: Control Tower adds its own SCP to registered OUs.
  depends_on = [aws_controltower_baseline.top_level, aws_controltower_baseline.nested]
}
