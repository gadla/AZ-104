[CmdletBinding(DefaultParameterSetName = 'Full')]
param(
    [string]$ResourceGroupName = 'rg-az104-m06-demo',
    [string]$Location = 'westeurope',
    [string]$VmSize = 'Standard_B2s',
    [Parameter(Mandatory, ParameterSetName = 'Full')]
    [SecureString]$AdminPassword,
    [Parameter(Mandatory, ParameterSetName = 'NetworkOnly')]
    [switch]$NetworkOnly
)

$ErrorActionPreference = 'Stop'
$templateName = if ($NetworkOnly) { 'm06-load-balancer-network.bicep' } else { 'm06-load-balancer-vms.bicep' }
$templateFile = Join-Path $PSScriptRoot $templateName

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
    if ($NetworkOnly) {
        throw "Resource group '$ResourceGroupName' does not exist. Deploy the VMs first."
    }
    Write-Host "Creating resource group '$ResourceGroupName' in '$Location'."
    $group = New-AzResourceGroup -Name $ResourceGroupName -Location $Location `
        -DefaultProfile $context -ErrorAction Stop
}
else {
    Write-Host "Using existing resource group '$ResourceGroupName' in '$($group.Location)'."
}
$names = @('pip-m06-lb', 'nsg-m06-web')
if (-not $NetworkOnly) {
    $names += @('vnet-m06-lb', 'nic-m06-web1', 'nic-m06-web2', 'vm-m06-web1', 'vm-m06-web2')
}
$existing = @(Get-AzResource -ResourceGroupName $ResourceGroupName -DefaultProfile $context -ErrorAction Stop |
    Where-Object { $_.Name -in $names })
if ($existing.Count) {
    throw "One or more Demo 1 resources already exist in '$ResourceGroupName'. Inspect them before deploying."
}

$parameters = @{
    location = $group.Location
}
if (-not $NetworkOnly) {
    $parameters.vmSize = $VmSize
    $parameters.adminPassword = $AdminPassword
}

try {
    $deploymentPrefix = if ($NetworkOnly) { 'm06-lb-network' } else { 'm06-lb-vms' }
    $deployment = New-AzResourceGroupDeployment -Name "$deploymentPrefix-$([guid]::NewGuid().ToString('N').Substring(0, 8))" `
        -ResourceGroupName $ResourceGroupName -TemplateFile $templateFile `
        -TemplateParameterObject $parameters -Mode Incremental -DefaultProfile $context -ErrorAction Stop
    if ($deployment.ProvisioningState -ne 'Succeeded') {
        throw "Deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
    }
    Write-Host "Deployment completed in '$ResourceGroupName'."
}
finally {
    $parameters.Clear()
    $AdminPassword = $null
}
