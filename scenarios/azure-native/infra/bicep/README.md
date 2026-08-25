# Bicep deployment

The template creates the private source estate but deliberately does not
register the Azure Migrate appliance or put credentials in VM extension command
lines. The root `scripts\Deploy-Lab.ps1 -Scenario AzureNative` command performs preflight, deploys this template, and
then invokes the shared guest-configuration phases.

Key Vault and the staging storage account have public network access disabled
by default; Storage shared-key access is also disabled. The template creates
private endpoints, private DNS zones, VNet links, and DNS zone groups for Key
Vault and Blob Storage.

The root deployment command also supports the explicitly approved
`-UseTemporaryPolicyExemption` path. It supplies a validated deployer IPv4
`/32`, enables the public data-plane endpoints with deny-by-default ACLs for
that address only, then disables public access and removes the network rules,
temporary roles, and exemption tag in `finally`. Follow the private recovery
procedure in `labs\01-deploy-source\README.md` only for private-only or
interrupted deployments.

```powershell
$env:ONPREM_LAB_ADMIN_PASSWORD = '<generated secure value>'
az deployment group what-if --resource-group <rg> --parameters .\scenarios\azure-native\infra\bicep\main.bicepparam
az deployment group create --resource-group <rg> --parameters .\scenarios\azure-native\infra\bicep\main.bicepparam
```

Verify the SQL 2016 SP3 Developer image and all VM sizes in the selected region
before deployment. The SQL image intentionally has Trusted Launch disabled
because legacy marketplace image capabilities vary; the Windows Server roles
enable it by default.
