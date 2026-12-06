# Getting started

## Prerequisites

- **AWS Control Tower landing zone** in the home Region (landing zone 3.x or 4.x), with
  the Security OU, the Log Archive and Audit accounts, and IAM Identity Center (managed
  by Control Tower or by you).
- **AFT management account**: create it with Control Tower Account Factory before
  deploying AFT, in a registered OU (Infrastructure, or a dedicated OU). AFT must not be
  deployed into the management account.
- **Administrator access** to the Control Tower management account for the bootstrap.
- **OpenTofu 1.9+** locally (or Terraform 1.9+).
- **GitHub**: an organization or user for this repository and four empty repositories
  for AFT: `aft-account-request`, `aft-global-customizations`,
  `aft-account-customizations`, `aft-account-provisioning-customizations`.
- **Service quotas**: the default limit of accounts per organization is low; request an
  increase before vending many accounts.

## 1. Create the instance

Create a repository from this template (for example `your-org/aws-account-factory`).
Replace every placeholder: emails and OU ids in `aft-account-request/terraform/accounts.tf`,
budget emails in `aft-account-customizations/*/terraform/main.tf`, CIDRs in
`aft-account-customizations/network/terraform/main.tf`.

## 2. Bootstrap the management account

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # set github_owner and factory_repository
tofu init
tofu apply
```

Then move its state to the bucket it created: copy `backend.tf.example` to `backend.tf`,
set the bucket name and run `tofu init -migrate-state`.

## 3. Configure GitHub

Repository variables:

| Variable | Value |
| --- | --- |
| `MANAGEMENT_ACCOUNT_ID` | Control Tower management account id |
| `AWS_REGION` | Control Tower home Region |
| `STATE_BUCKET` | `state_bucket` output of the bootstrap |
| `AFT_PUBLISH_APP_ID` | Optional: GitHub App used by `publish-aft-repos` |

Secret `AFT_PUBLISH_APP_PRIVATE_KEY` only if you use `publish-aft-repos`.

Environments:

- `management-plan`: deployment branches limited to `main`. No reviewers.
- `management`: deployment branches limited to `main`, required reviewers (the platform
  team). Its jobs can do anything in the organization.

Protect `main` with required pull request reviews and the `validate` checks.

## 4. Configure the roots

Copy the examples in `config/` and edit them:

```bash
cp config/organization.tfvars.example config/organization.tfvars
cp config/identity-center.tfvars.example config/identity-center.tfvars
cp config/aft.tfvars.example config/aft.tfvars
```

These files hold account ids, not secrets; commit them in the instance.

`organization`:

- If you kept the Sandbox OU that Control Tower offers at setup, set
  `organizational_units.sandbox.existing = true`; otherwise this root creates it.
- `control_tower.baseline_version`: the latest `AWSControlTowerBaseline` compatible with
  your landing zone (5.0 for landing zone 4.0; check `aws controltower list-baselines`).
- `control_tower.identity_center_enabled_baseline_arn`: when Control Tower manages IAM
  Identity Center, the ARN of the enabled `IdentityCenterBaseline`
  (`aws controltower list-enabled-baselines`).

`identity-center`:

- `create_groups = false` if an external IdP provisions groups through SCIM.
- Review `assignments`: OU paths expand to every active account below them.

`aft`: account ids of the management, Log Archive, Audit and AFT management accounts,
`github_owner`, and the features you want.

## 5. Apply

Open a pull request. `validate` runs and `plan` comments the plans of `organization` and
`identity-center`. After merge, `apply` plans each root in `management-plan` and waits
for a reviewer in `management` before applying the saved plan: `organization`, then
`identity-center` and `aft`.

Deploying AFT takes about 30 minutes.

## 6. Connect AFT to GitHub

In the AFT management account, open Developer Tools > Settings > Connections, select the
pending connection AFT created and finish the handshake with GitHub, granting access to
the four AFT repositories.

## 7. Publish the AFT repositories

```bash
scripts/split-aft-repos.sh --push --owner your-org
```

or configure the `publish-aft-repos` workflow, which does the same after every merge
that touches an `aft-*` folder. See [AFT repositories](aft-repositories.md).

Pushing `aft-account-provisioning-customizations` and `aft-account-request` starts
their pipelines in the AFT management account.

## 8. Vend accounts

Copy the `aft_managed_organizational_units` output of `organization` into the nested OU
values in `accounts.tf`. Start with the Network account alone (it hosts the Transit Gateway
and IPAM pools other accounts use), then add the others. Follow progress in the AFT
management account: the `aft-account-request-processor` Lambda, the
`aft-account-provisioning-framework` Step Function and the per-account
`<account-id>-customizations-pipeline` CodePipeline.

After the Network account exists, set `ipam_delegated_admin_account_id` in
`config/organization.tfvars` to its id, and let `identity-center` assign groups to the new
accounts (the daily `drift` workflow shows the pending assignments).

## Upgrading AFT

Read the AFT release notes, change the `?ref=` of the module and
`aft_framework_repo_git_ref` in `aft/main.tf` to the same tag, open a pull request and
review the plan after merge.
