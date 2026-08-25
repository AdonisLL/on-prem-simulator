[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rootDeploy = Get-Command "$root\scripts\Deploy-Lab.ps1"
$scenarioDeploy = Get-Command "$root\scenarios\azure-native\scripts\Deploy-Lab.ps1"
$rootText = Get-Content "$root\scripts\Deploy-Lab.ps1" -Raw
$scenarioText = Get-Content "$root\scenarios\azure-native\scripts\Deploy-Lab.ps1" -Raw
$bicepMain = Get-Content "$root\scenarios\azure-native\infra\bicep\main.bicep" -Raw
$bicepShared = Get-Content "$root\scenarios\azure-native\infra\bicep\modules\shared.bicep" -Raw
$terraformVariables = Get-Content "$root\scenarios\azure-native\infra\terraform\variables.tf" -Raw
$terraformMain = Get-Content "$root\scenarios\azure-native\infra\terraform\main.tf" -Raw

$requirements = @{
    'root dispatcher exposes exemption switch' =
        $rootDeploy.Parameters.ContainsKey('UseTemporaryPolicyExemption')
    'Azure-native deployment exposes exemption switch' =
        $scenarioDeploy.Parameters.ContainsKey('UseTemporaryPolicyExemption')
    'root dispatcher exposes deployer prefix' =
        $rootDeploy.Parameters.ContainsKey('DeployerAddressPrefix')
    'Azure-native deployment exposes deployer prefix' =
        $scenarioDeploy.Parameters.ContainsKey('DeployerAddressPrefix')
    'root dispatcher forwards Azure-native deployer prefix' =
        ($rootText -match "Scenario -eq 'AzureNative'" -and
         $rootText -match "arguments\.DeployerAddressPrefix = .DeployerAddressPrefix")
    'Bicep exposes temporary access parameter' =
        $bicepMain -match 'param enableTemporaryDeploymentAccess bool = false'
    'Bicep exposes temporary deployer prefix' =
        $bicepMain -match 'param temporaryDeploymentAddressPrefix string'
    'Bicep gates Key Vault and Storage public endpoints' =
        ([regex]::Matches($bicepShared, "publicNetworkAccess:\s*enableTemporaryDeploymentAccess \? 'Enabled' : 'Disabled'").Count -eq 2)
    'Bicep restricts both network ACLs to deny by default' =
        ([regex]::Matches($bicepShared, "defaultAction:\s*'Deny'").Count -eq 2)
    'Bicep restricts both network ACLs to the deployer prefix' =
        ([regex]::Matches($bicepShared, "value:\s*split\(temporaryDeploymentAddressPrefix, '/'\)\[0\]").Count -eq 2)
    'Bicep creates private Blob Storage access' =
        ($bicepShared -match 'privatelink\.blob\.' -and
         $bicepShared -match "groupIds:\s*\['blob'\]")
    'Terraform exposes temporary access variable' =
        $terraformVariables -match 'variable "enable_temporary_deployment_access"'
    'Terraform exposes temporary deployer prefix' =
        $terraformVariables -match 'variable "temporary_deployment_address_prefix"'
    'Terraform tags only the resource group for exemption' =
        $terraformMain -match 'SecurityControl = "Ignore"'
    'Terraform gates both public endpoints' =
        ([regex]::Matches($terraformMain, 'public_network_access_enabled\s*=\s*var\.enable_temporary_deployment_access').Count -eq 2)
    'Terraform restricts both network ACLs to deny by default' =
        ([regex]::Matches($terraformMain, 'default_action\s*=\s*"Deny"').Count -eq 2)
    'Terraform restricts both network ACLs to the deployer prefix' =
        ([regex]::Matches($terraformMain, 'ip_rules\s*=\s*var\.enable_temporary_deployment_access \? \[local\.temporary_deployment_ip_address\] : \[\]').Count -eq 2)
    'Terraform creates private Blob Storage access' =
        ($terraformMain -match 'resource "azurerm_private_endpoint" "storage_blob"' -and
         $terraformMain -match 'subresource_names\s*=\s*\["blob"\]')
    'deployment verifies restricted network rules' =
        $scenarioText -match 'temporary network access is not restricted to'
    'deployment removes temporary operator roles' =
        ($scenarioText -match "role assignment delete --assignee .operatorPrincipalId[\s\S]+Key Vault Secrets Officer" -and
         $scenarioText -match "role assignment delete --assignee .operatorPrincipalId[\s\S]+Storage Blob Data Contributor")
    'cleanup disables Key Vault public access' =
        ($scenarioText -match 'az keyvault update[\s\S]+--public-network-access Disabled' -and
         $scenarioText -match 'az keyvault update[\s\S]+--default-action Deny')
    'cleanup disables Storage public access' =
        $scenarioText -match 'az storage account update[\s\S]+--public-network-access Disabled'
    'cleanup removes deployer network rules' =
        ($scenarioText -match 'az keyvault network-rule remove' -and
         $scenarioText -match 'az storage account network-rule remove')
    'cleanup restores or deletes the exemption tag' =
        ($scenarioText -match 'az tag update[\s\S]+--operation Merge' -and
         $scenarioText -match 'az tag update[\s\S]+--operation Delete')
    'cleanup preserves primary deployment failures' =
        ($scenarioText -match '\$deploymentError = \$_' -and
         $scenarioText -match 'Cleanup failures:')
}

$failed = $requirements.GetEnumerator() | Where-Object { -not $_.Value }
if ($failed) {
    throw (($failed | ForEach-Object Key) -join [Environment]::NewLine)
}

Write-Host 'Temporary policy exemption contract passed.'
