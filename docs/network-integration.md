# Network integration

The Network account (Infrastructure OU) is vended by AFT with
`account_customizations_name = "network"`. Its customization,
`aft-account-customizations/network/terraform`, calls the hub module of
[`damianarata/aws-network-hub-template`](https://github.com/damianarata/aws-network-hub-template):

```hcl
module "network_hub" {
  source = "git::https://github.com/damianarata/aws-network-hub-template.git//modules/network-hub?ref=v0.1.0"
  # ...
}
```

The same module can be deployed standalone from that repository (`live/hub`); use one way
or the other for a given Network account, never both.

```mermaid
flowchart LR
  AR[account request: network] --> AFT[AFT pipeline for the Network account]
  AFT --> GC[global customizations]
  GC --> NC[network customization]
  NC --> MOD[modules/network-hub @ v0.1.0]
  MOD --> TGW[Transit Gateway + route tables per segment]
  MOD --> IPAM[IPAM + pool per segment]
  MOD --> INS[Inspection / egress VPC]
  MOD --> SSV[Shared services VPC: endpoints, resolver]
  TGW -- RAM --> ORG[Organization or OUs]
  IPAM -- RAM --> ORG
```

## Inputs used

| Input | Value in the customization | Notes |
| --- | --- | --- |
| `name` | `network-hub` | Prefix of every resource name. |
| `ipam` | `{ cidr = "10.0.0.0/8", shared_cidr = "10.0.0.0/16" }` | Organization supernet and the slice for hub VPCs. |
| `segments` | `prod = 10.32.0.0/12`, `nonprod = 10.48.0.0/12` | One Transit Gateway route table and one RAM-shared IPAM pool each. Match Workloads/Prod and Workloads/NonProd. |
| `ram_principals` | `null` (whole organization) | Use OU ARNs (`organization_unit_arns` output of `organization/`) to keep Sandbox out. |
| `inspection` | `{ firewall_enabled = true }` | AWS Network Firewall in the inspection VPC. Set `false` for NAT-only egress. |
| `tags` | `{ cost-center = "platform" }` | On top of AFT's `managed_by = AFT` default tag. |

Outputs used: `transit_gateway_id`, `ipam_pool_ids`, `segments`,
`nat_gateway_public_ips`. The customization also writes the first three to SSM
Parameter Store under `/network-hub/` in the Network account.

## Contract to confirm

The interface above was read from the module while `aws-network-hub-template` was being
built, before `v0.1.0` was tagged. Before the first apply, confirm:

- [ ] Tag `v0.1.0` exists and `modules/network-hub` keeps these input names and types:
      `name`, `tags`, `ipam { cidr, shared_cidr }`, `segments`, `ram_principals`,
      `inspection { firewall_enabled }`.
- [ ] Outputs `transit_gateway_id`, `ipam_pool_ids`, `segments`, `nat_gateway_public_ips` exist.
- [ ] The module runs with **HashiCorp Terraform** at the version AFT uses
      (`terraform_version` in `aft/`, default 1.10.5) and the AWS provider 6.x: no
      OpenTofu-only features (provider `for_each`, `enabled` meta-argument, early variable
      evaluation in `source`).
- [ ] The module needs only the default `aws` provider (the one AFT renders for the
      target account): no `configuration_aliases`.
- [ ] Prerequisites in the management account are done by `organization/`: RAM sharing
      with AWS Organizations (`enable_ram_sharing_with_organization`) and, if the module
      expects it, the Network account as IPAM delegated administrator
      (`ipam_delegated_admin_account_id`).

## Spokes

Workload accounts attach to the hub with `modules/spoke-vpc` of the same repository.
Add it to the `workload` customization when you are ready: read the segment from the
account's custom field (`/aft/account-request/custom-fields/environment`), allocate the
VPC from the segment's shared IPAM pool and attach it to the shared Transit Gateway. The
`workloads-network-guardrails` SCP allows spokes to create their attachment but not to
change Transit Gateway routing; association and propagation are done by the hub (or by
the hub's `spoke_association_role`).
