variable "aws_region" {
  description = "Control Tower home Region."
  type        = string
  default     = "us-east-1"
}

variable "organizational_units" {
  description = <<-EOT
    OUs keyed by a short identifier. `parent` is the key of another OU (one level of
    nesting) or null for a child of the root. `existing = true` looks the OU up by name
    instead of creating it (Control Tower creates Security, and Sandbox when chosen at
    landing zone setup). `register` enables AWSControlTowerBaseline on the OU so AFT can
    vend accounts into it. `policies` are SCP names from policies/scp/<name>.json.tftpl
    attached directly to the OU; children inherit them.
  EOT
  type = map(object({
    name     = string
    parent   = optional(string)
    existing = optional(bool, false)
    register = optional(bool, true)
    policies = optional(list(string), [])
  }))

  default = {
    security       = { name = "Security", existing = true, register = false, policies = ["baseline-guardrails"] }
    infrastructure = { name = "Infrastructure", policies = ["baseline-guardrails", "security-services-protection"] }
    workloads      = { name = "Workloads", policies = ["baseline-guardrails", "security-services-protection", "workloads-network-guardrails"] }
    prod           = { name = "Prod", parent = "workloads" }
    nonprod        = { name = "NonProd", parent = "workloads" }
    sandbox        = { name = "Sandbox", policies = ["baseline-guardrails", "security-services-protection", "sandbox-guardrails"] }
    policy_staging = { name = "PolicyStaging", policies = ["baseline-guardrails"] }
    suspended      = { name = "Suspended", register = false, policies = ["deny-all"] }
  }

  validation {
    condition = alltrue([
      for k, ou in var.organizational_units :
      ou.parent == null || try(var.organizational_units[ou.parent].parent == null, false)
    ])
    error_message = "parent must be the key of a top-level OU in organizational_units (one level of nesting is supported)."
  }

  validation {
    condition = alltrue(flatten([
      for ou in var.organizational_units : [for p in ou.policies : fileexists("${path.module}/policies/scp/${p}.json.tftpl")]
    ]))
    error_message = "Every policy must have a file policies/scp/<name>.json.tftpl."
  }
}

variable "control_tower" {
  description = <<-EOT
    Registration of created OUs with AWS Control Tower through AWSControlTowerBaseline.
    baseline_version must be the latest compatible with the landing zone version
    (5.0 for landing zone 4.0). Set identity_center_enabled_baseline_arn when Control
    Tower manages IAM Identity Center (aws controltower list-enabled-baselines); leave
    null when the landing zone opted out of Identity Center management.
  EOT
  type = object({
    register_ous                         = optional(bool, true)
    baseline_version                     = optional(string, "5.0")
    identity_center_enabled_baseline_arn = optional(string)
  })
  default = {}
}

variable "scp_exempt_role_names" {
  description = "IAM role names (wildcards allowed) not affected by the guardrail SCPs. Keep Control Tower and AFT roles here."
  type        = list(string)
  default = [
    "AWSControlTowerExecution",
    "AWSAFTExecution",
    "AWSAFTService",
    "stacksets-exec-*",
    "OrganizationAccountAccessRole",
  ]
}

variable "allowed_regions" {
  description = <<-EOT
    When non-empty, baseline-guardrails denies regional actions outside these Regions
    (global services exempted). Prefer the Control Tower Region deny control, which is
    maintained by AWS; use this only when you cannot enable it.
  EOT
  type        = list(string)
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_ram_sharing_with_organization" {
  description = "Enable AWS RAM sharing with AWS Organizations, needed by the network hub to share the Transit Gateway and IPAM pools with OUs or the whole organization."
  type        = bool
  default     = true
}

variable "ipam_delegated_admin_account_id" {
  description = "Account delegated as Amazon VPC IPAM administrator for the organization (usually the Network account). null skips the delegation; set it after AFT vends the Network account."
  type        = string
  default     = null

  validation {
    condition     = var.ipam_delegated_admin_account_id == null || can(regex("^[0-9]{12}$", var.ipam_delegated_admin_account_id))
    error_message = "ipam_delegated_admin_account_id must be a 12-digit account id."
  }
}
