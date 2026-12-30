[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Location = 'westeurope',
    [string]$WebAppName,
    [string]$AdminUsername = 'azureadmin',
    [switch]$RemoveDemoGroup
)

$ErrorActionPreference = 'Stop'
$resourceGroupName = 'rg-az104-m09-demo'
$templateFile = Join-Path $PSScriptRoot 'm09-lab-preparation.bicep'
$providers = @('Microsoft.Web', 'Microsoft.ContainerInstance', 'Microsoft.App', 'Microsoft.OperationalInsights', 'Microsoft.Network', 'Microsoft.Compute')
$names = @('vnet-demo09', 'nsg-demo09', 'pip-demo09', 'vm-demo09')

foreach ($module in @('Az.Accounts', 'Az.Resources', 'Az.Network', 'Az.Compute')) {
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

if ($RemoveDemoGroup) {
    $group = Get-AzResourceGroup -Name $resourceGroupName -DefaultProfile $context -ErrorAction SilentlyContinue
    if (-not $group) {
        Write-Host "Resource group '$resourceGroupName' does not exist. Nothing to remove."
        return
    }
    if ($PSCmdlet.ShouldProcess($resourceGroupName, 'Remove resource group and all resources in it')) {
        Remove-AzResourceGroup -Name $resourceGroupName -Force -DefaultProfile $context -ErrorAction Stop | Out-Null
        Write-Host "Removed resource group '$resourceGroupName'."
    }
    return
}

$adminPassword = Read-Host -AsSecureString -Prompt 'Jump VM administrator password'
$deadline = (Get-Date).AddMinutes(10)
foreach ($ns in $providers) {
    $state = (Get-AzResourceProvider -ProviderNamespace $ns -DefaultProfile $context -ErrorAction Stop | Select-Object -First 1).RegistrationState
    if ($state -ne 'Registered') {
        Write-Host "Registering $ns (current state: $state)."
        Register-AzResourceProvider -ProviderNamespace $ns -DefaultProfile $context -ErrorAction Stop | Out-Null
    }
    do {
        $state = (Get-AzResourceProvider -ProviderNamespace $ns -DefaultProfile $context -ErrorAction Stop | Select-Object -First 1).RegistrationState
        if ($state -eq 'Registered') { break }
        if ((Get-Date) -gt $deadline) { throw "Timed out waiting for $ns to register. Current state: $state" }
        Start-Sleep -Seconds 15
    } while ($true)
    Write-Host "$ns is Registered."
}

$group = Get-AzResourceGroup -Name $resourceGroupName -DefaultProfile $context -ErrorAction SilentlyContinue
if ($group) {
    if ($group.Location.Replace(' ', '') -ne $Location.Replace(' ', '')) {
        throw "Resource group '$resourceGroupName' is in '$($group.Location)', not '$Location'."
    }
    $existing = @(Get-AzResource -ResourceGroupName $resourceGroupName -DefaultProfile $context -ErrorAction Stop |
        Where-Object { $_.Name -in $names })
    if ($existing.Count) {
        throw "Lab resources already exist in '$resourceGroupName': $(($existing.Name) -join ', '). Inspect them before deploying."
    }
    Write-Host "Using existing resource group '$resourceGroupName' in '$($group.Location)'."
}
else {
    New-AzResourceGroup -Name $resourceGroupName -Location $Location -Tag @{ Purpose = 'ClassroomDemo' } `
        -DefaultProfile $context -ErrorAction Stop | Out-Null
    Write-Host "Created resource group '$resourceGroupName' in '$Location'."
}

$webAppNameGenerated = -not $WebAppName
$chars = 'abcdefghijklmnopqrstuvwxyz'
for ($attempt = 1; $attempt -le 5; $attempt++) {
    if ($webAppNameGenerated) {
        $suffix = -join (1..3 | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
        $WebAppName = "az104-d09-web-$suffix"
    }
    $body = @{ name = $WebAppName; type = 'Microsoft.Web/sites' } | ConvertTo-Json -Compress
    $path = "/subscriptions/$($context.Subscription.Id)/providers/Microsoft.Web/checkNameAvailability?api-version=2022-09-01"
    $response = Invoke-AzRestMethod -Method POST -Path $path -Payload $body -DefaultProfile $context -ErrorAction Stop
    $result = $response.Content | ConvertFrom-Json
    if ($result.nameAvailable) { break }
    if (-not $webAppNameGenerated -or $attempt -eq 5) {
        throw "Web app name '$WebAppName' is not available: $($result.message). Choose another name with -WebAppName."
    }
}
Write-Host "Web app name: $WebAppName (use it in Demo 2)."

$parameters = @{
    location      = $Location.Replace(' ', '').ToLowerInvariant()
    adminUsername = $AdminUsername
    adminPassword = [System.Net.NetworkCredential]::new('', $adminPassword).Password
}
$deployment = New-AzResourceGroupDeployment -Name "m09-lab-$([guid]::NewGuid().ToString('N').Substring(0, 8))" `
    -ResourceGroupName $resourceGroupName -TemplateFile $templateFile `
    -TemplateParameterObject $parameters -Mode Incremental -DefaultProfile $context -ErrorAction Stop
if ($deployment.ProvisioningState -ne 'Succeeded') {
    throw "Lab deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
}

$jumpIp = (Get-AzPublicIpAddress -ResourceGroupName $resourceGroupName -Name 'pip-demo09' -DefaultProfile $context -ErrorAction Stop).IpAddress
Write-Host "Lab preparation completed in '$resourceGroupName'."
Write-Host "Jump VM public IP: $jumpIp. RDP is not opened by the script; use Defender for Cloud just-in-time access."
Write-Host "Backup storage account (container app-backups): $($deployment.Outputs['backupStorageAccountName'].Value)"
Write-Host 'Create the App Service plan, web app, container instance, and container app in the portal during the demos.'
