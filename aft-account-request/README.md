# aft-account-request

Account requests for AWS Control Tower Account Factory for Terraform (AFT). AFT's
`ct-aft-account-request` CodePipeline runs `terraform/` on every push to the configured
branch.

- Add an account: add an entry to `local.accounts` in `terraform/accounts.tf`.
- Update an account (tags, customizations, OU move): change its entry. The email is the
  request id: do not change it.
- Remove an entry: AFT removes the account from its tables and closes nothing; close or
  move the account to the Suspended OU separately.

`backend.jinja` and `aft-providers.jinja` are rendered by AFT at run time; do not commit
`backend.tf` or `aft-providers.tf`. `modules/aft-account-request` is copied unchanged
from the AFT repository (Apache-2.0).
