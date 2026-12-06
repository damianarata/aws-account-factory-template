output "instance_arn" {
  value = local.instance_arn
}

output "permission_set_arns" {
  value = { for k, ps in aws_ssoadmin_permission_set.this : k => ps.arn }
}

output "group_ids" {
  value = local.group_ids
}

output "assignment_count" {
  value = length(aws_ssoadmin_account_assignment.this)
}
