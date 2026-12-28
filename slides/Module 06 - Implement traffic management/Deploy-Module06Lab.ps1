[CmdletBinding()]
param(
    [string]$ResourceGroupName = 'rg-az104-m06-demo',
    [string]$AppGatewayResourceGroupName = 'rg-az104-m06-appgw-demo',
    [string]$Location = 'westeurope',
    [string]$VmSize = 'Standard_B2s',
    [Parameter(Mandatory)]
    [SecureString]$AdminPassword
)

$ErrorActionPreference = 'Stop'
if ($ResourceGroupName -eq $AppGatewayResourceGroupName) {
    throw 'The Application Gateway demo must use a separate resource group.'
}
foreach ($module in @('Az.Accounts', 'Az.Resources')) {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        throw "Azure PowerShell module '$module' is required."
    }
}
if (-not (Get-Command bicep -ErrorAction SilentlyContinue)) {
    throw 'Bicep CLI is required.'
}

$lbScript = Join-Path $PSScriptRoot 'Deploy-LoadBalancerVMs.ps1'
$monitorScript = Join-Path $PSScriptRoot 'Deploy-NetworkMonitor.ps1'
$appTemplate = Join-Path $PSScriptRoot 'm06-application-gateway-vms.bicep'
foreach ($file in @($lbScript, $monitorScript, $appTemplate,
        (Join-Path $PSScriptRoot 'm06-load-balancer-vms.bicep'),
        (Join-Path $PSScriptRoot 'm06-load-balancer-network.bicep'),
        (Join-Path $PSScriptRoot 'main.bicep'))) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Required file not found: $file"
    }
}

$context = Get-AzContext
if (-not $context -or -not $context.Account -or -not $context.Tenant.Id -or -not $context.Subscription.Id) {
    throw 'Sign in with Connect-AzAccount and select the intended subscription before running this script.'
}
Write-Host "Active tenant: $($context.Tenant.Id)"
Write-Host "Active subscription: $($context.Subscription.Name) ($($context.Subscription.Id))"

$appVmNames = @('vm-images1', 'vm-images2', 'vm-video1', 'vm-video2',
    'vm-contoso1', 'vm-contoso2', 'vm-fabrikam1', 'vm-fabrikam2')
$demoNames = @('pip-m06-lb', 'nsg-m06-web', 'vnet-m06-lb', 'nic-m06-web1',
    'nic-m06-web2', 'vm-m06-web1', 'vm-m06-web2', 'lb-m06-demo',
    'vnet-nm1', 'vnet-nm2', 'nsg-nm1', 'nsg-nm2', 'nic-vmnm1', 'nic-vmnm2', 'vmnm1', 'vmnm2')
$appNames = @('pip-m06-appgw', 'nsg-m06-appgw-web', 'vnet-m06-appgw', 'agw-m06-demo') +
    $appVmNames + @($appVmNames | ForEach-Object { "nic-$_"; "disk-$_" })
$groups = @(Get-AzResourceGroup -DefaultProfile $context -ErrorAction Stop)
foreach ($check in @(
        @{ Name = $ResourceGroupName; ResourceNames = $demoNames },
        @{ Name = $AppGatewayResourceGroupName; ResourceNames = $appNames }
    )) {
    $existingGroup = $groups | Where-Object { $_.ResourceGroupName -eq $check.Name }
    if ($existingGroup) {
        if ($existingGroup.Location.Replace(' ', '') -ne $Location.Replace(' ', '')) {
            throw "Resource group '$($check.Name)' is in '$($existingGroup.Location)', not '$Location'."
        }
        $existing = @(Get-AzResource -ResourceGroupName $check.Name -DefaultProfile $context -ErrorAction Stop |
            Where-Object { $_.Name -in $check.ResourceNames })
        if ($existing.Count) {
            throw "Demo resources already exist in '$($check.Name)': $(($existing.Name) -join ', '). Inspect them before deploying."
        }
    }
}

try {
    & $lbScript -ResourceGroupName $ResourceGroupName -Location $Location -VmSize $VmSize -AdminPassword $AdminPassword
    & $monitorScript -ResourceGroupName $ResourceGroupName -Location $Location -VmSize $VmSize -AdminPassword $AdminPassword

    $appGroup = $groups | Where-Object { $_.ResourceGroupName -eq $AppGatewayResourceGroupName }
    if (-not $appGroup) {
        $appGroup = New-AzResourceGroup -Name $AppGatewayResourceGroupName -Location $Location `
            -DefaultProfile $context -ErrorAction Stop
    }
    $parameters = @{
        location = $appGroup.Location
        vmSize = $VmSize
        adminPassword = $AdminPassword
    }
    $deployment = New-AzResourceGroupDeployment -Name "m06-appgw-vms-$([guid]::NewGuid().ToString('N').Substring(0, 8))" `
        -ResourceGroupName $AppGatewayResourceGroupName -TemplateFile $appTemplate `
        -TemplateParameterObject $parameters -Mode Incremental -DefaultProfile $context -ErrorAction Stop
    if ($deployment.ProvisioningState -ne 'Succeeded') {
        throw "Application Gateway VM deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
    }
    Write-Host "Application Gateway frontend public IP: $($deployment.Outputs.publicIpAddress.Value)"
    Write-Host 'Preparation completed. Create the DNS records and Application Gateway manually.'
}
finally {
    if ($parameters) { $parameters.Clear() }
    $AdminPassword = $null
}
