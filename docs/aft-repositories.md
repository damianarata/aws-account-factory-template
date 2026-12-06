# AFT repositories

## What AFT expects

AFT is configured with four repositories (`account_request_repo_name`,
`global_customizations_repo_name`, `account_customizations_repo_name`,
`account_provisioning_customizations_repo_name`) and one branch for each. Its
CodePipelines check out each repository and its CodeBuild jobs work from the
repository root:

| Repository | Layout AFT requires | Run by |
| --- | --- | --- |
| account request | `terraform/` at the root, with `backend.jinja` and `aft-providers.jinja` | `ct-aft-account-request` pipeline |
| global customizations | `terraform/` and `api_helpers/` at the root | `aft-global-customizations-terraform` CodeBuild, per account |
| account customizations | `<customization-name>/terraform/` and `<customization-name>/api_helpers/` | `aft-account-customizations-terraform` CodeBuild, per account |
| account provisioning customizations | `terraform/` at the root, defining the `aft-account-provisioning-customizations` state machine | `ct-aft-account-provisioning-customizations` pipeline |

AFT has no setting for a subdirectory, so one repository with four folders cannot be fed
to AFT directly. Pointing the four settings to the same repository does not work either:
each pipeline would look for its own layout at the same root.

## Decision

This template keeps the AFT deployment root and the four AFT repositories in one
repository, each in its own `aft-*` folder that mirrors the root of the repository it
becomes. `scripts/split-aft-repos.sh` publishes each folder as its own repository with
`git subtree split`, keeping the folder's history.

Why:

- A template must be created in one step. Four template repositories plus one for the
  deployment would have to be kept in sync by hand.
- Changes that span repositories (a new OU used by an account request and an SCP; a new
  customization and the request that selects it) are reviewed in one pull request.
- `validate` checks every folder together: formatting, `tofu validate` of each root
  and each customization, and the folder layout AFT requires.

Trade-off: after the split, the four AFT repositories are where AFT reads from. Choose
one of the two ways to work and stay with it:

| Mode | Where you edit | How AFT sees changes |
| --- | --- | --- |
| Monorepo (recommended) | This repository | The `publish-aft-repos` workflow (or the script) pushes each folder to its AFT repository after merge. Protect the AFT repositories so only that push can write to them. |
| Split | Each AFT repository | Delete the `aft-*` folders here after the first split. This repository keeps `bootstrap/`, `organization/`, `identity-center/` and `aft/`. |

## Splitting

```bash
# Create split branches (aft-split/<folder>) from the current HEAD:
scripts/split-aft-repos.sh

# Create split branches and push each one to the main branch of its repository:
scripts/split-aft-repos.sh --push --owner your-org
```

Repository names default to the folder names and match `repository_names` in `aft/`.
The repositories must exist and be empty (or have history created by this script).

Each folder carries the upstream `.jinja` files. AFT renders them to `backend.tf` and
`aft-providers.tf` at run time; never commit those generated files (they are ignored).

## Things AFT does that are easy to miss

- **Terraform, not OpenTofu.** The CodeBuild jobs download HashiCorp Terraform
  (`terraform_version` in `aft/`). Keep the four repositories, and every module they
  call, compatible with that version.
- **No tfvars.** AFT runs `terraform plan/apply` without `-var-file`, and the upstream
  `.gitignore` ignores `*.tfvars`. Put settings in `locals`, or read the account's
  custom fields from SSM (`/aft/account-request/custom-fields/<key>`).
- **`api_helpers/` is mandatory.** The jobs `chmod` and source the pre/post scripts and
  `pip install -r api_helpers/python/requirements.txt`; missing files fail the build.
- **Customization names are folder names.** A request with
  `account_customizations_name = "network"` fails if `network/` does not exist.
- **Nested OUs** are referenced as `Name (ou-xxxx-xxxxxxxx)`. Copy them from the
  `organization/` output `aft_managed_organizational_units`.
- **GitHub connection.** With `vcs_provider = "github"`, AFT creates an AWS
  CodeConnections connection in `PENDING` state. Complete it in the console (Developer
  Tools > Settings > Connections) in the AFT management account and grant the GitHub app
  access to the four repositories.
