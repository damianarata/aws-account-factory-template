# aft-account-provisioning-customizations

Terraform for the `aft-account-provisioning-customizations` Step Function that AFT runs
for each account after provisioning and before the global and account customizations.
It is applied in the AFT management account by AFT's
`ct-aft-account-provisioning-customizations` pipeline.

The content is the upstream AFT default (a single `Pass` state, Apache-2.0). Replace
`terraform/states/customizations.asl.json` to integrate external systems (ServiceNow,
CMDB, approvals) through Lambda or service integrations; keep the state machine name.
