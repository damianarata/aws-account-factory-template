# Customization of the Network account (Infrastructure OU): the central networking hub
# from damianarata/aws-network-hub-template. Bump `ref` deliberately; the module's
# inputs and outputs are its contract (see docs/network-integration.md).
#
# AFT runs this with HashiCorp Terraform. *.tfvars files are not read by AFT and are
# ignored by git in AFT repositories, so settings live in locals.

locals {
  name = "network-hub"

  # Organization supernet and the slice used by the hub VPCs (inspection, shared services).
  ipam_cidr        = "10.0.0.0/8"
  ipam_shared_cidr = "10.0.0.0/16"

  # One Transit Gateway route table and one shared IPAM pool per segment. Spokes in
  # Workloads/Prod use `prod`, spokes in Workloads/NonProd use `nonprod`. Sandbox accounts
  # are not connected (sandbox-guardrails SCP denies Transit Gateway attachments).
  segments = {
    prod = {
      ipam_cidr = "10.32.0.0/12"
    }
    nonprod = {
      ipam_cidr = "10.48.0.0/12"
    }
  }

  tags = {
    "cost-center" = "platform"
  }
}

module "network_hub" {
  source = "git::https://github.com/damianarata/aws-network-hub-template.git//modules/network-hub?ref=v0.1.0"

  name = local.name
  tags = local.tags

  ipam = {
    cidr        = local.ipam_cidr
    shared_cidr = local.ipam_shared_cidr
  }

  segments = local.segments

  # null shares the Transit Gateway, resolver rules and IPAM pools with the whole
  # organization. Restrict to OU ARNs (organization root output organizational_unit_arns)
  # to keep Sandbox out of the RAM shares.
  ram_principals = null

  inspection = {
    firewall_enabled = true
  }
}

# Hub identifiers in this account's Parameter Store, for operators and for spoke
# pipelines that assume a role in the Network account.
resource "aws_ssm_parameter" "hub" {
  for_each = {
    "transit-gateway-id" = module.network_hub.transit_gateway_id
    "ipam-pool-ids"      = jsonencode(module.network_hub.ipam_pool_ids)
    "segments"           = jsonencode(module.network_hub.segments)
  }

  name  = "/network-hub/${each.key}"
  type  = "String"
  value = each.value
}
