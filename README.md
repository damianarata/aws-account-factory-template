# aws-account-factory-template

A template for an AWS multi-account landing zone on top of AWS Control Tower. It deploys
the official [Account Factory for Terraform (AFT)](https://github.com/aws-ia/terraform-aws-control_tower_account_factory),
lays out the organizational units AWS recommends, attaches a small set of service control
policies, manages IAM Identity Center access, and ships ready-to-use AFT repositories:
one account request per OU and a customization that turns the Network account into a
central networking hub with [`aws-network-hub-template`](https://github.com/damianarata/aws-network-hub-template).

Create one instance per organization from this template and keep that instance's
configuration (tfvars, account requests, customizations) in the instance.

```mermaid
flowchart LR
  subgraph GH[GitHub Actions in this repository]
    B[bootstrap] --> O[organization: OUs, SCPs, Control Tower registration]
    O --> I[identity-center: groups, permission sets, assignments]
    O --> A[aft: deploys AFT in the AFT management account]
  end
  A --> P[AFT CodePipelines]
  subgraph R[Four AFT repositories, split from this one]
    R1[aft-account-request]
    R2[aft-global-customizations]
    R3[aft-account-customizations]
    R4[aft-account-provisioning-customizations]
  end
  R --> P
  P --> V[Vended accounts: Network, Shared Services, Workloads, Sandbox]
  R3 -. network customization .-> H[modules/network-hub from aws-network-hub-template]
```

## How it works

| Piece | Applied by | What it does |
| --- | --- | --- |
| `bootstrap/` | An administrator, once, in the Control Tower management account | GitHub OIDC provider, state bucket, `account-factory-plan` and `account-factory-apply` roles |
| `organization/` | GitHub Actions | OUs (Infrastructure, Workloads/Prod, Workloads/NonProd, Sandbox, PolicyStaging, Suspended), their registration with Control Tower, SCPs, RAM sharing and IPAM delegation |
| `identity-center/` | GitHub Actions | IAM Identity Center groups, permission sets and group assignments by OU |
| `aft/` | GitHub Actions | The AFT module pinned to a release, wired to the four repositories on GitHub |
| `aft-account-request/` | AFT CodePipeline | One account request per OU |
| `aft-global-customizations/` | AFT CodePipeline | Baseline applied to every vended account |
| `aft-account-customizations/` | AFT CodePipeline | `network`, `shared-services`, `workload`, `sandbox` customizations |
| `aft-account-provisioning-customizations/` | AFT CodePipeline | Upstream default provisioning Step Function |
| `scripts/split-aft-repos.sh` | You | Publishes each `aft-*` folder as its own repository, as AFT requires |

AFT reads each of its four repositories from the repository root, so they cannot live as
folders of one repository at run time. This template keeps them together so they are
versioned, reviewed and validated as one unit, and splits them with `git subtree` when
publishing. See [AFT repositories](docs/aft-repositories.md) for the reasoning and the
workflow.

## Organization layout

| OU | Accounts | Created by | SCPs |
| --- | --- | --- | --- |
| Security | Log Archive, Audit | Control Tower landing zone | `baseline-guardrails` |
| Infrastructure | Network, Shared Services, AFT management | `organization/` + AFT | `baseline-guardrails`, `security-services-protection` |
| Workloads / Prod, NonProd | One account per workload and environment | `organization/` + AFT | inherited from Workloads: the two above + `workloads-network-guardrails` |
| Sandbox | Experimentation accounts | `organization/` + AFT | baseline + security + `sandbox-guardrails` |
| PolicyStaging | Accounts to test SCP changes | `organization/` | `baseline-guardrails` |
| Suspended | Accounts being closed | `organization/` | `deny-all` |

Details in [Architecture](docs/architecture.md) and [Guardrails](docs/guardrails.md).

## Getting started (summary)

1. Set up an AWS Control Tower landing zone (Security OU with Log Archive and Audit).
2. Create the AFT management account in its own OU with Control Tower Account Factory.
3. Create a repository from this template and run `bootstrap/` locally with administrator
   credentials in the management account.
4. Configure the GitHub environments `management` (required reviewers) and
   `management-plan` (default branch only) and the repository variables.
5. Merge to apply `organization/`, `identity-center/` and `aft/`.
6. Finish the AWS CodeConnections connection to GitHub in the AFT management account.
7. Split the four AFT folders into their repositories and push them.
8. Push an account request; AFT vends the account and runs its customizations.

The full walkthrough is in [Getting started](docs/getting-started.md).

## Documentation

- [Getting started](docs/getting-started.md): prerequisites and every step to the first vended account.
- [Architecture](docs/architecture.md): OUs, accounts, roots, state, credentials and pipelines.
- [AFT repositories](docs/aft-repositories.md): why one template repository and four AFT repositories, and how to split them.
- [Guardrails](docs/guardrails.md): SCPs, Control Tower registration and IAM Identity Center.
- [Network integration](docs/network-integration.md): the Network account customization and the `network-hub` module contract.
- [CI/CD](docs/delivery.md): GitHub Actions for this repository versus AFT's own CodePipelines.

## Requirements

- An AWS Control Tower landing zone (version 3.x or 4.x) in the home Region.
- A dedicated AFT management account.
- OpenTofu 1.9 or later for `bootstrap/`, `organization/`, `identity-center/` and `aft/`
  (Terraform 1.9 or later also works).
- HashiCorp Terraform inside AFT: AFT's CodeBuild jobs download Terraform
  (`terraform_version` in `aft/`) to run the four AFT repositories. Keep those
  repositories, and modules they use, compatible with Terraform.
- A GitHub organization or user to host this repository and the four AFT repositories.

## Licensing and attribution

New code in this repository is under the [MIT License](LICENSE). It reuses code from AWS
under its original licenses; see [NOTICE](NOTICE) and [third_party/licenses](third_party/licenses).
