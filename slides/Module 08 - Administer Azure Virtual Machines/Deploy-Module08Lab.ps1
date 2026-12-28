[CmdletBinding()]
param(
    [string]$ResourceGroupName = 'rg-az104-m08-demo',
    [string]$Location = 'westeurope'
)

$ErrorActionPreference = 'Stop'
$templateFile = Join-Path $PSScriptRoot 'm08-lab-preparation.bicep'

foreach ($module in @('Az.Accounts', 'Az.Resources')) {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        throw "Azure PowerShell module '$module' is required."
    }
}
if (-not (Get-Command bicep -ErrorAction SilentlyContinue)) {
    throw 'Bicep CLI is required.'
}
if (-not (Test-Path -LiteralPath $templateFile -PathType Leaf)) {
    throw "Template not found: $templateFile"
}

$context = Get-AzContext
if (-not $context -or -not $context.Account -or -not $context.Tenant.Id -or -not $context.Subscription.Id) {
    throw 'Sign in with Connect-AzAccount and select the intended subscription before running this script.'
}
Write-Host "Active tenant: $($context.Tenant.Id)"
Write-Host "Active subscription: $($context.Subscription.Name) ($($context.Subscription.Id))"

$group = Get-AzResourceGroup -DefaultProfile $context -ErrorAction Stop |
    Where-Object { $_.ResourceGroupName -eq $ResourceGroupName }
if (-not $group) {
    Write-Host "Creating resource group '$ResourceGroupName' in '$Location'."
    $group = New-AzResourceGroup -Name $ResourceGroupName -Location $Location `
        -DefaultProfile $context -ErrorAction Stop
}
elseif ($group.Location.Replace(' ', '') -ne $Location.Replace(' ', '')) {
    throw "Resource group '$ResourceGroupName' is in '$($group.Location)', not '$Location'."
}
else {
    Write-Host "Using existing resource group '$ResourceGroupName' in '$($group.Location)'."
}

$names = @('vnet-demo08', 'nsg-demo08', 'pip-demo08')
$existing = @(Get-AzResource -ResourceGroupName $ResourceGroupName -DefaultProfile $context -ErrorAction Stop |
    Where-Object { $_.Name -in $names })
if ($existing.Count) {
    throw "Lab resources already exist in '$ResourceGroupName': $(($existing.Name) -join ', '). Inspect them before deploying."
}

$parameters = @{ location = $group.Location.Replace(' ', '').ToLowerInvariant() }
$deployment = New-AzResourceGroupDeployment -Name "m08-lab-$([guid]::NewGuid().ToString('N').Substring(0, 8))" `
    -ResourceGroupName $ResourceGroupName -TemplateFile $templateFile `
    -TemplateParameterObject $parameters -Mode Incremental -DefaultProfile $context -ErrorAction Stop
if ($deployment.ProvisioningState -ne 'Succeeded') {
    throw "Lab deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
}

Write-Host "Lab network and public IP preparation completed in '$ResourceGroupName'."
Write-Host 'Add the RDP rule and create the VM during Demo 1.'
