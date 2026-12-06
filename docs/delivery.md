# CI/CD

Two delivery systems work side by side.

## GitHub Actions: this repository

Runs the roots that live outside AFT and validates everything, AFT folders included.
Authentication uses GitHub OIDC to roles created by `bootstrap/`; no AWS keys are stored.

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `validate` | Pull request, push to `main` | `tofu fmt -check`; `tofu validate` of `bootstrap`, `organization`, `identity-center`, `aft`; `tofu test` of `organization` (SCP rendering and size); AFT layout check; `terraform validate` of every AFT root with the Terraform version AFT runs; actionlint; shellcheck. |
| `plan` | Pull request touching `organization/`, `identity-center/` or `config/` | Plans both roots with `account-factory-plan` (read-only) and comments the plan. Skipped for forks. |
| `apply` | Push to `main`, manual | For `organization`, then `identity-center` and `aft`: plan in `management-plan`, then apply the saved plan in `management` after review. Roots without changes skip the apply job. |
| `drift` | Daily, manual | Plans every root without applying. New accounts appear here as pending Identity Center assignments. |
| `publish-aft-repos` | Push to `main` touching `aft-*`, manual | Splits each `aft-*` folder and pushes it to its AFT repository (monorepo mode). |

`aft/` is never planned from a pull request: its plan assumes `AWSControlTowerExecution`
in other accounts (administrator), so it only runs on merged code.

## AWS CodePipeline: AFT

AFT brings its own pipelines in the AFT management account. They read the four AFT
repositories through an AWS CodeConnections connection and run HashiCorp Terraform in
CodeBuild with AFT's own S3 backend.

| Pipeline or job | Source | Runs |
| --- | --- | --- |
| `ct-aft-account-request` | `aft-account-request` | Writes account requests to DynamoDB; AFT vends or updates accounts. |
| `ct-aft-account-provisioning-customizations` | `aft-account-provisioning-customizations` | Deploys the provisioning customizations Step Function. |
| `<account-id>-customizations-pipeline` | `aft-global-customizations` + `aft-account-customizations` | Created per account; runs global, then account customizations. |
| `aft-invoke-customizations` (Step Function) | Manual | Re-runs customizations for selected accounts, OUs or tags. |

Why not move AFT's work to GitHub Actions: AFT's pipelines are part of the product. They
are triggered by account events (new account, account update, account move), run with
roles AFT creates in every account, and keep per-account state. Replacing them would
mean maintaining a fork of AFT. GitHub Actions therefore only validates the AFT folders
(the same checks that would otherwise fail inside CodeBuild) and publishes them.

Consequences:

- A merged change to `aft-account-customizations` does not re-run customizations on
  existing accounts by itself: AFT runs them for new or updated accounts. Start
  `aft-invoke-customizations` to roll a change out to existing accounts.
- Pipeline results live in CodePipeline and CodeBuild in the AFT management account.
  Subscribe to AFT's `aft-notifications` and `aft-failure-notifications` SNS topics.
