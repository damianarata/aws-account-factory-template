# Organization-level switches the network hub depends on.

resource "aws_ram_sharing_with_organization" "this" {
  count = var.enable_ram_sharing_with_organization ? 1 : 0
}

resource "aws_vpc_ipam_organization_admin_account" "this" {
  count = var.ipam_delegated_admin_account_id == null ? 0 : 1

  delegated_admin_account_id = var.ipam_delegated_admin_account_id
}
