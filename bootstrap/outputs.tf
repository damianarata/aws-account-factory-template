output "account_id" {
  value = local.account_id
}

output "oidc_provider_arn" {
  value = local.oidc_provider_arn
}

output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

output "apply_role_arn" {
  value = aws_iam_role.apply.arn
}

output "plan_role_arn" {
  value = aws_iam_role.plan.arn
}
