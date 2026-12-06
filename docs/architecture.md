# Architecture

## Organization

The layout follows the AWS whitepaper
[Organizing Your AWS Environment Using Multiple Accounts](https://docs.aws.amazon.com/whitepapers/latest/organizing-your-aws-environment/organizing-your-aws-environment.html)
and [AWS Organizations OU guidance](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_ous.html):
group accounts by function and by the policies they need, not by company structure.

```mermaid
flowchart TB
  Root((Root)) --> M[Management account<br/>Control Tower, Organizations, IAM Identity Center, billing]
  Root --> SEC[Security OU]
  Root --> INF[Infrastructure OU]
  Root --> WL[Workloads OU]
  Root --> SB[Sandbox OU]
  Root --> PS[PolicyStaging OU]
  Root --> SUS[Suspended OU]
  SEC --> LA[Log Archive]
  SEC --> AU[Audit / Security Tooling]
  INF --> NET[Network]
  INF --> SS[Shared Services]
  INF --> AFTM[AFT management]
  WL --> PROD[Prod OU]
  WL --> NP[NonProd OU]
  PROD --> P1[app-prod accounts]
  NP --> N1[app-nonprod accounts]
  SB --> S1[sandbox accounts]
```

| Account | OU | Created by | Purpose |
| --- | --- | --- | --- |
| Management | Root | You | Control Tower, Organizations, billing, IAM Identity Center. No workloads. |
| Log Archive | Security | Control Tower | Immutable CloudTrail and Config logs. |
| Audit | Security | Control Tower | Security tooling: GuardDuty, Security Hub, Config aggregation (delegated administrator). |
| AFT management | Infrastructure (or a dedicated OU) | Control Tower Account Factory, before AFT | Runs AFT: pipelines, Step Functions, Lambda, DynamoDB, state. |
| Network | Infrastructure | AFT (`network` customization) | Transit Gateway, IPAM, inspection and egress, shared endpoints, DNS. |
| Shared Services | Infrastructure | AFT (`shared-services`) | Shared tooling for every workload. |
| `<app>-prod`, `<app>-nonprod` | Workloads/Prod, Workloads/NonProd | AFT (`workload`) | One account per workload and environment. |
| `sandbox-<team>` | Sandbox | AFT (`sandbox`) | Experiments, off the corporate network, budget-capped. |

`PolicyStaging` holds test accounts where SCP changes are attached first. `Suspended`
holds accounts on their way to closure, with a deny-all SCP.

## Roots and state

| Root | Applied | State key | Credentials |
| --- | --- | --- | --- |
| `bootstrap` | Once, by an administrator | `factory/bootstrap.tfstate` (after migration) | Local administrator in the management account |
| `organization` | GitHub Actions on change | `factory/organization.tfstate` | `account-factory-apply` (management account) |
| `identity-center` | GitHub Actions on change and on schedule | `factory/identity-center.tfstate` | `account-factory-apply` |
| `aft` | GitHub Actions on change | `factory/aft.tfstate` | `account-factory-apply`; the AFT module assumes `AWSControlTowerExecution` in AFT management, Log Archive and Audit |
| `aft-*` folders | AFT CodePipelines in the AFT management account | AFT's own S3 backend in the AFT management account | `AWSAFTAdmin` / `AWSAFTExecution` |

The three GitHub-driven roots share the bucket created by `bootstrap/`, with S3 native
locking (`use_lockfile`). AFT keeps its own state in the AFT management account: a bucket
and DynamoDB lock table with replication to `tf_backend_secondary_region`.

`identity-center` is a separate root from `organization` because its assignments expand
OU paths to the accounts inside them at plan time. Those lookups need OUs that already
exist; keeping them apart avoids unknown `for_each` keys when OUs are created.

## Order of operations

```mermaid
sequenceDiagram
  participant Admin
  participant GHA as GitHub Actions
  participant Mgmt as Management account
  participant AFT as AFT management account
  Admin->>Mgmt: Control Tower landing zone (Security OU, Log Archive, Audit)
  Admin->>Mgmt: Account Factory: AFT management account
  Admin->>Mgmt: tofu apply bootstrap/
  GHA->>Mgmt: organization/ (OUs, baselines, SCPs)
  GHA->>Mgmt: identity-center/
  GHA->>AFT: aft/ (AFT module)
  Admin->>AFT: Complete CodeConnections connection to GitHub
  Admin->>AFT: Push the four AFT repositories
  AFT->>Mgmt: Vend accounts into registered OUs
  AFT->>AFT: Global, then account customizations per account
  GHA->>Mgmt: identity-center/ (scheduled) assigns groups to new accounts
```

## Credentials and trust

No long-lived AWS secret is stored in GitHub.

| Who | Assumes | Trusted for |
| --- | --- | --- |
| Pull request plan of `organization/` and `identity-center/` | `account-factory-plan` (ReadOnlyAccess + state read) | `repo:<owner>/<repo>:pull_request` and the default branch |
| Plan on the default branch (all roots) | `account-factory-apply` | `repo:<owner>/<repo>:environment:management-plan` |
| Apply | `account-factory-apply` (AdministratorAccess) | `repo:<owner>/<repo>:environment:management` |
| AFT pipelines | `AWSAFTAdmin`, `AWSAFTExecution`, `AWSAFTService` | Created by AFT |

The `aft/` root is never planned from a pull request: planning it assumes
`AWSControlTowerExecution`, an administrator role in other accounts, and pull request
code must not get that. It is planned after merge, in the `management-plan` environment
(restricted to the default branch), and applied in `management` after a reviewer reads
that plan.

## AFT flow for one account

1. A push to `aft-account-request` runs `ct-aft-account-request`: Terraform writes one
   item per request to the `aft-request` DynamoDB table.
2. AFT vends or updates the account through Control Tower Account Factory (Service
   Catalog), or through Organizations plus Control Tower auto-enrollment when
   `account_vending_method = "organizations"`.
3. The account provisioning framework runs: account metadata, `AWSAFTExecution` role,
   custom fields to SSM, the `aft-account-provisioning-customizations` Step Function.
4. AFT creates a CodePipeline for the account that runs global customizations, then the
   account customization named in the request.
5. Re-run customizations on existing accounts with the `aft-invoke-customizations` Step
   Function.
