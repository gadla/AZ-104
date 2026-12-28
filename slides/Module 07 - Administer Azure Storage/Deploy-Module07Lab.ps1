[CmdletBinding()]
param(
    [string]$ResourceGroupName = 'rg-az104-m07-demo',
    [string]$Location = 'westeurope',
    [string]$VmSize = 'Standard_D4s_v5',
    [string]$AdminUsername = 'azureadmin',
    [switch]$ReplaceVm,
    [Parameter(Mandatory)]
    [SecureString]$AdminPassword
)

$ErrorActionPreference = 'Stop'
$templateName = if ($ReplaceVm) { 'm07-replacement-vm.bicep' } else { 'm07-lab-preparation.bicep' }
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
    if ($ReplaceVm) {
        throw "Resource group '$ResourceGroupName' does not exist. Deploy the lab first."
    }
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

$resources = @(Get-AzResource -ResourceGroupName $ResourceGroupName -DefaultProfile $context -ErrorAction Stop)
$names = if ($ReplaceVm) {
    @('vm-m07-demo', 'osdisk-m07-2025')
}
else {
    @('vnet-m07-demo', 'pip-m07-demo', 'nsg-m07-demo', 'nic-m07-demo',
        'vm-m07-demo', 'osdisk-m07-demo', 'jit-m07-demo', "$($group.Location)/jit-m07-demo")
}
$existing = @($resources | Where-Object { $_.Name -in $names })
if ($existing.Count) {
    throw "Lab resources already exist in '$ResourceGroupName': $(($existing.Name) -join ', '). Inspect them before deploying."
}
if ($ReplaceVm) {
    $nic = @($resources | Where-Object { $_.Name -eq 'nic-m07-demo' -and $_.ResourceType -eq 'Microsoft.Network/networkInterfaces' })
    $publicIp = @($resources | Where-Object { $_.Name -eq 'pip-m07-demo' -and $_.ResourceType -eq 'Microsoft.Network/publicIPAddresses' })
    if ($nic.Count -ne 1 -or $publicIp.Count -ne 1) {
        throw 'Replacement requires the existing nic-m07-demo and pip-m07-demo resources.'
    }
    $nicDetails = Get-AzResource -ResourceId $nic[0].ResourceId -ExpandProperties -DefaultProfile $context -ErrorAction Stop
    if ($nicDetails.Properties.virtualMachine.id) {
        throw 'nic-m07-demo is attached to a VM. Preserve it and remove the old VM before replacing it.'
    }
    $ipConfigurations = @($nicDetails.Properties.ipConfigurations)
    $expectedIp = @($ipConfigurations | Where-Object {
        $_.properties.subnet.id -like '*/virtualNetworks/vnet-m07-demo/subnets/snet-vm' -and
        $_.properties.publicIPAddress.id -eq $publicIp[0].ResourceId
    })
    if ($expectedIp.Count -ne 1 -or $nicDetails.Properties.networkSecurityGroup.id -notlike '*/networkSecurityGroups/nsg-m07-demo') {
        throw 'nic-m07-demo must retain the lab subnet, public IP, and network security group before replacement.'
    }
}

$parameters = @{
    location = $group.Location.Replace(' ', '').ToLowerInvariant()
    adminUsername = $AdminUsername
    adminPassword = $AdminPassword
    vmSize = $VmSize
}
try {
    $deployment = New-AzResourceGroupDeployment -Name "m07-lab-$([guid]::NewGuid().ToString('N').Substring(0, 8))" `
        -ResourceGroupName $ResourceGroupName -TemplateFile $templateFile `
        -TemplateParameterObject $parameters -Mode Incremental -DefaultProfile $context -ErrorAction Stop
    if ($deployment.ProvisioningState -ne 'Succeeded') {
        throw "Deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
    }
    Write-Host "Lab preparation completed in '$ResourceGroupName'."
    Write-Host "VM public IP: $($deployment.Outputs.publicIpAddress.Value)"
    Write-Host 'Assign the VM login role and request JIT access before connecting with the Microsoft Entra user.'
}
finally {
    $parameters.Clear()
    $AdminPassword = $null
}
