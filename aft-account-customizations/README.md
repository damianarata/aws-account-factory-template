# aft-account-customizations

One folder per customization. An account request selects one with
`account_customizations_name`; AFT's `aft-account-customizations-terraform` CodeBuild job
renders `<name>/terraform/*.jinja` and runs `<name>/terraform/` with `AWSAFTExecution` in
the account, after the global customizations.

| Folder | Used by | What it does |
| --- | --- | --- |
| `network` | Network account (Infrastructure) | Central networking hub from `damianarata/aws-network-hub-template//modules/network-hub?ref=v0.1.0` |
| `shared-services` | Shared Services account (Infrastructure) | Cost budget; place for shared tooling |
| `workload` | Workloads/Prod and Workloads/NonProd accounts | Cost budget; place for the spoke VPC |
| `sandbox` | Sandbox accounts | Tight cost budget |
| `ACCOUNT_TEMPLATE` | Nobody | Upstream AFT skeleton: copy it to start a new customization |

Each folder needs `api_helpers/` (pre/post scripts and `python/requirements.txt`) and
`terraform/` with the two `.jinja` files: the CodeBuild job fails without them.
