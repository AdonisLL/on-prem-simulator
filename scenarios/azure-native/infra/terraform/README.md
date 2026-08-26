# Terraform deployment

This implementation mirrors the Bicep source estate and reuses the shared guest
configuration. It intentionally leaves backend configuration to the operator so
local workshops and managed remote state can use the same root module.

Key Vault and the staging storage account have public network access disabled
by default; Storage shared-key access is also disabled. Terraform creates
private endpoints, private DNS zones, VNet links, and DNS zone groups for Key
Vault and Blob Storage.

The root deployment command also supports the explicitly approved
`-UseTemporaryPolicyExemption` path. Terraform temporarily tags only the
resource group and permits authenticated deployment access from one validated
deployer IPv4 `/32`; the lifecycle script disables public access and removes
the network rules, temporary roles, and exemption tag in `finally`. Follow the
private recovery procedure in `labs\01-deploy-source\README.md` only for
private-only or interrupted deployments.

```powershell
$env:ARM_SUBSCRIPTION_ID = az account show --query id --output tsv
$env:TF_VAR_admin_password = '<generated secure value>'
terraform -chdir=scenarios\azure-native\infra\terraform init
terraform -chdir=scenarios\azure-native\infra\terraform plan -out lab.tfplan
terraform -chdir=scenarios\azure-native\infra\terraform apply lab.tfplan
```

Do not commit `.tfstate`, plan files, or variable files containing secrets.
Verify regional VM sizes and the SQL Server 2016 SP3 Developer marketplace image
before planning. Use a new `deployment_id` after deleting a lab so a soft-deleted
purge-protected Key Vault name is not reused. Appliance registration remains an
interactive lab step.
