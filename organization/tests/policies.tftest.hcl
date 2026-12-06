# Plans the organization root against a mocked AWS provider: renders every SCP, checks
# it is valid JSON under the 5,120 character limit, and checks the attachments.

mock_provider "aws" {
  mock_data "aws_organizations_organization" {
    defaults = {
      roots = [{ id = "r-abcd", arn = "arn:aws:organizations::000000000000:root/o-example/r-abcd", name = "Root", policy_types = [] }]
    }
  }

  mock_data "aws_organizations_organizational_units" {
    defaults = {
      children = [{ id = "ou-abcd-security", arn = "arn:aws:organizations::000000000000:ou/o-example/ou-abcd-security", name = "Security" }]
    }
  }

  mock_resource "aws_organizations_organizational_unit" {
    defaults = {
      id  = "ou-abcd-12345678"
      arn = "arn:aws:organizations::000000000000:ou/o-example/ou-abcd-12345678"
    }
  }

  mock_resource "aws_organizations_policy" {
    defaults = {
      id = "p-12345678"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
}

run "default_layout" {
  command = plan

  assert {
    condition     = length(aws_organizations_policy.scp) == 5
    error_message = "Expected the five default SCPs."
  }

  assert {
    condition     = alltrue([for p in aws_organizations_policy.scp : length(p.content) <= 5120])
    error_message = "An SCP exceeds 5,120 characters."
  }

  assert {
    condition     = alltrue([for p in aws_organizations_policy.scp : can(jsondecode(p.content).Statement)])
    error_message = "An SCP is not valid policy JSON."
  }

  assert {
    condition     = length(aws_controltower_baseline.top_level) == 4 && length(aws_controltower_baseline.nested) == 2
    error_message = "Expected Infrastructure, Workloads, Sandbox, PolicyStaging and Prod, NonProd to be registered."
  }

  assert {
    condition     = !contains(keys(aws_organizations_policy_attachment.scp), "security/security-services-protection")
    error_message = "security-services-protection must not be attached to Security."
  }
}

run "region_restriction_fits" {
  command = plan

  variables {
    allowed_regions = ["us-east-1", "us-west-2", "eu-west-1"]
  }

  assert {
    condition     = length(aws_organizations_policy.scp["baseline-guardrails"].content) <= 5120
    error_message = "baseline-guardrails with the region statement exceeds 5,120 characters."
  }

  assert {
    condition     = strcontains(aws_organizations_policy.scp["baseline-guardrails"].content, "DenyOutsideAllowedRegions")
    error_message = "The region statement is missing."
  }
}
