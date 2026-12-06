# aft-global-customizations

Terraform applied by AFT to every account it vends, before the account's own
customizations. AFT's `aft-global-customizations-terraform` CodeBuild job renders
`terraform/*.jinja` into `backend.tf` and `aft-providers.tf` and runs `terraform/` with
the `AWSAFTExecution` role in the target account.

- `api_helpers/pre-api-helpers.sh` and `post-api-helpers.sh` run before and after
  Terraform (AWS CLI or Python from `api_helpers/python/requirements.txt`). Keep them;
  the job fails when they are missing.
- Re-run on existing accounts with the `aft-invoke-customizations` Step Function.
