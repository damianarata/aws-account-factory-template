# Guardrails

Three layers, from the outside in:

1. **Control Tower controls**: mandatory and strongly recommended controls on every
   registered OU (CloudTrail, Config, log archive protection, root user restrictions).
   Enable the **Region deny** control in the landing zone settings rather than writing your
   own region SCP.
2. **Service control policies** from `organization/policies/scp/`, attached by OU.
3. **IAM Identity Center** permission sets: who can do what in each account.

SCPs never affect the management account. Keep it for Control Tower, Organizations,
billing and Identity Center.

## Registering OUs with Control Tower

AFT can only vend accounts into OUs registered with Control Tower. `organization/`
creates OUs and registers them by enabling the `AWSControlTowerBaseline` baseline
(`aws_controltower_baseline`), parents before children. OUs marked `existing = true`
(Security, and Sandbox when Control Tower created it) are only looked up.

| Setting | Notes |
| --- | --- |
| `control_tower.baseline_version` | Latest compatible with the landing zone: 4.0 for landing zone 3.2 to 3.3, 5.0 for 4.0. |
| `control_tower.identity_center_enabled_baseline_arn` | Required when Control Tower manages IAM Identity Center. |
| `register = false` | For OUs that must not be governed by Control Tower (Suspended). |

After a landing zone update, Control Tower may report OUs as "update required": bump
`baseline_version` and apply.

## Service control policies

Each `*.json.tftpl` is rendered with `exempt_role_arns` (Control Tower, AFT and StackSets
roles, from `scp_exempt_role_names`), `allowed_regions` and `partition`, then minified.
Statements are adapted from
[aws-samples/service-control-policy-examples](https://github.com/aws-samples/service-control-policy-examples)
(MIT-0).

| Policy | Attached to | Denies |
| --- | --- | --- |
| `baseline-guardrails` | Security, Infrastructure, Workloads, Sandbox, PolicyStaging | Leaving the organization; root user actions except bucket policy recovery; account instances of IAM Identity Center; IAM users, access keys and passwords; disabling EBS default encryption and S3 account public access block; RAM shares to external principals; optionally regions outside `allowed_regions`. |
| `security-services-protection` | Infrastructure, Workloads, Sandbox | Disabling or altering GuardDuty, Security Hub, IAM Access Analyzer; deleting VPC flow logs. Not attached to Security, where the Audit account administers these services. |
| `workloads-network-guardrails` | Workloads (inherited by Prod and NonProd) | Internet gateways, VPC peering, VPN, Direct Connect, Global Accelerator; owning Transit Gateways or their routing. Egress and connectivity go through the Network account. Spokes may still create their Transit Gateway VPC attachment. |
| `sandbox-guardrails` | Sandbox | Connecting to the corporate network (Transit Gateway attachments, peering, VPN, Direct Connect, RAM invitations); reserved capacity, Savings Plans, domain registration and Shield Advanced. |
| `deny-all` | Suspended | Everything, except the exempt Control Tower and AFT roles. |

Add a policy by creating `organization/policies/scp/<name>.json.tftpl` and listing
`<name>` in an OU's `policies`. `tofu test` in `organization/` renders every policy and
fails if one exceeds the 5,120 character SCP limit.

### Limits to keep in mind

- At most **5 SCPs attached directly** to an OU or account, counting `FullAWSAccess` and the
  SCP Control Tower attaches to registered OUs. Workloads uses all five; attach new
  workload policies to Prod or NonProd, or merge them into an existing policy.
- SCPs are inherited. Attach shared policies to the parent OU (Workloads) rather than to
  each child.
- Test changes in **PolicyStaging** first: move a test account there, attach the new
  version, then promote.

### Exempt roles

`scp_exempt_role_names` must keep `AWSControlTowerExecution`, `AWSAFTExecution`,
`AWSAFTService` and `stacksets-exec-*`; otherwise AFT customizations and Control Tower
operations fail. A break-glass role can be added, with monitoring on its use.

## IAM Identity Center

`identity-center/` manages, in the account that administers Identity Center:

- **Groups** (`groups`): created in the identity store, or looked up by display name when
  an external IdP provisions them through SCIM (`create_groups = false`).
- **Permission sets** (`permission_sets`): AWS managed policies, optional inline policy,
  session duration. Defaults: `AdministratorAccess` (1 hour), `PowerUserAccess`,
  `ReadOnlyAccess`, `ViewOnlyAccess`, `SecurityAudit`, `NetworkAdministrator`, `Billing`.
- **Assignments** (`assignments`): group + permission set + OU paths and/or account ids.
  OU paths (`Infrastructure`, `Workloads/Prod`) expand to every active account below
  them at plan time, so accounts vended later are covered on the next apply.

Default assignments:

| Group | Permission set | Where |
| --- | --- | --- |
| `platform-admins` | AdministratorAccess | Security, Infrastructure, Workloads, Sandbox |
| `platform-network` | NetworkAdministrator | Infrastructure |
| `platform-network` | ReadOnlyAccess | Workloads |
| `security-audit` | SecurityAudit | Security, Infrastructure, Workloads, Sandbox |
| `developers` | PowerUserAccess | Workloads/NonProd, Sandbox |
| `developers` | ReadOnlyAccess | Workloads/Prod |

Recommendations:

- Use an external IdP with SCIM and MFA; keep `create_groups = true` only for small setups.
- Do not assign anything to the management account through OU paths (it is not in any
  OU). Grant it explicitly, by account id, to as few people as possible.
- Consider delegating Identity Center administration to a member account; permission
  sets assigned to the management account can still only be managed from it.
- AFT's account request also sets `SSOUserEmail` for each account (Control Tower creates
  that user and gives it access). Point it to a platform mailbox, not a person.
