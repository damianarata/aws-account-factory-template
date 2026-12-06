variable "aws_region" {
  description = "Region of the IAM Identity Center instance (the Control Tower home Region)."
  type        = string
  default     = "us-east-1"
}

variable "create_groups" {
  description = <<-EOT
    true: create the groups in the Identity Center identity store. false: look them up
    by display name, for an external IdP (Entra ID, Okta, Google) that provisions groups
    through SCIM.
  EOT
  type        = bool
  default     = true
}

variable "groups" {
  description = "Groups keyed by display name, with a description."
  type        = map(string)
  default = {
    "platform-admins"  = "Break-glass and platform administrators"
    "platform-network" = "Network team: Transit Gateway, IPAM, DNS in the Network account"
    "security-audit"   = "Security team: read-only and security tooling across the organization"
    "developers"       = "Workload teams"
    "finance"          = "Billing and cost visibility"
  }
}

variable "permission_sets" {
  description = "Permission sets keyed by name. session_duration is ISO 8601 (PT1H to PT12H)."
  type = map(object({
    description         = string
    session_duration    = optional(string, "PT4H")
    managed_policy_arns = optional(list(string), [])
    inline_policy       = optional(string)
  }))
  default = {
    AdministratorAccess = {
      description         = "Full administrator. Short sessions."
      session_duration    = "PT1H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
    PowerUserAccess = {
      description         = "Everything except IAM and Organizations."
      managed_policy_arns = ["arn:aws:iam::aws:policy/PowerUserAccess"]
    }
    ReadOnlyAccess = {
      description         = "Read-only access to resources and data."
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
    }
    ViewOnlyAccess = {
      description         = "Console view without data access."
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/ViewOnlyAccess"]
    }
    SecurityAudit = {
      description         = "Security audit and read-only."
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/SecurityAudit", "arn:aws:iam::aws:policy/job-function/ViewOnlyAccess"]
    }
    NetworkAdministrator = {
      description         = "Network administration (job function)."
      managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/NetworkAdministrator"]
    }
    Billing = {
      description         = "Billing and Cost Management."
      session_duration    = "PT8H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/job-function/Billing"]
    }
  }
}

variable "assignments" {
  description = <<-EOT
    Group to permission set assignments. Targets are OU paths ("Infrastructure",
    "Workloads/Prod": one level of nesting) expanded to every ACTIVE account below them,
    and/or explicit account ids. Accounts vended later are picked up on the next apply
    (the scheduled drift workflow surfaces them).
  EOT
  type = list(object({
    group          = string
    permission_set = string
    ous            = optional(list(string), [])
    accounts       = optional(list(string), [])
  }))
  default = [
    { group = "platform-admins", permission_set = "AdministratorAccess", ous = ["Security", "Infrastructure", "Workloads", "Sandbox"] },
    { group = "platform-network", permission_set = "NetworkAdministrator", ous = ["Infrastructure"] },
    { group = "platform-network", permission_set = "ReadOnlyAccess", ous = ["Workloads"] },
    { group = "security-audit", permission_set = "SecurityAudit", ous = ["Security", "Infrastructure", "Workloads", "Sandbox"] },
    { group = "developers", permission_set = "PowerUserAccess", ous = ["Workloads/NonProd", "Sandbox"] },
    { group = "developers", permission_set = "ReadOnlyAccess", ous = ["Workloads/Prod"] },
  ]

  validation {
    condition     = alltrue([for a in var.assignments : length(a.ous) + length(a.accounts) > 0])
    error_message = "Each assignment needs at least one OU path or account id."
  }

  validation {
    condition     = alltrue(flatten([for a in var.assignments : [for p in a.ous : length(split("/", p)) <= 2]]))
    error_message = "OU paths support one level of nesting: \"Parent\" or \"Parent/Child\"."
  }

  validation {
    condition     = alltrue(flatten([for a in var.assignments : [for id in a.accounts : can(regex("^[0-9]{12}$", id))]]))
    error_message = "Account ids must be 12 digits."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}
