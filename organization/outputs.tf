output "organizational_unit_ids" {
  description = "OU ids keyed like organizational_units."
  value       = local.all_ids
}

output "organizational_unit_arns" {
  value = local.all_arns
}

output "aft_managed_organizational_units" {
  description = <<-EOT
    Value for control_tower_parameters.ManagedOrganizationalUnit in AFT account requests:
    the OU name for top-level OUs and "Name (ou-id)" for nested OUs. Copy these into
    aft-account-request/terraform/accounts.tf.
  EOT
  value = merge(
    { for k, ou in local.top_level : k => ou.name },
    { for k, ou in local.nested : k => "${ou.name} (${local.nested_ids[k]})" },
  )
}

output "service_control_policy_ids" {
  value = { for k, p in aws_organizations_policy.scp : k => p.id }
}
