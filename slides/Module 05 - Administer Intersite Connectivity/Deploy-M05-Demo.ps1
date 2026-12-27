$ErrorActionPreference = 'Stop'

$resourceGroupName = 'rg-az104-m05-demo'
$deploymentName = 'az104-m05-demo'
$location = 'westeurope'
$templateFile = Join-Path $PSScriptRoot 'm05-main.bicep'

foreach ($module in @('Az.Accounts', 'Az.Resources')) {
  if (-not (Get-Module -Name $module)) {
    $installedModules = @(Get-Module -ListAvailable -Name $module)
    if (-not $installedModules) {
      throw "Azure PowerShell module '$module' is required. Install Azure PowerShell, then run this script again."
    }
    $moduleToImport = $module
    if ($module -eq 'Az.Accounts') {
      $loadedAssembly = [AppDomain]::CurrentDomain.GetAssemblies() |
        Where-Object { $_.GetName().Name -eq 'Microsoft.Azure.PowerShell.AssemblyLoading' } |
        Select-Object -First 1
      if ($loadedAssembly) {
        $matchingModule = $installedModules | Where-Object {
          $assemblyPath = Join-Path (Split-Path $_.Path -Parent) 'Microsoft.Azure.PowerShell.AssemblyLoading.dll'
          (Test-Path -LiteralPath $assemblyPath) -and
            [System.Reflection.AssemblyName]::GetAssemblyName($assemblyPath).Version -eq $loadedAssembly.GetName().Version
        } | Select-Object -First 1
        if (-not $matchingModule) {
          throw "The loaded Az.Accounts assembly has no matching installed module. Open a new PowerShell session and try again."
        }
        $moduleToImport = $matchingModule.Path
      }
    }
    try {
      Import-Module -Name $moduleToImport -ErrorAction Stop
    }
    catch {
      throw "Could not import '$module'. Open a new PowerShell session and try again. Details: $($_.Exception.Message)"
    }
  }
}
if (-not (Get-Command bicep -ErrorAction SilentlyContinue)) {
  throw 'Bicep CLI is required. Install it, then run this script again.'
}
if (-not (Test-Path -LiteralPath $templateFile)) {
  throw "Bicep template not found: $templateFile"
}

$context = Get-AzContext
if (-not $context -or -not $context.Account -or -not $context.Subscription.Id) {
  Write-Host 'Azure PowerShell is not signed in. Starting Azure sign-in.'
  Connect-AzAccount -ErrorAction Stop | Out-Null
  $context = Get-AzContext
}
if (-not $context -or -not $context.Account -or -not $context.Subscription.Id) {
  throw 'Could not read the active Azure PowerShell subscription.'
}
Write-Host "Active subscription: $($context.Subscription.Name) ($($context.Subscription.Id))"

$existingGroup = Get-AzResourceGroup -DefaultProfile $context -ErrorAction Stop |
  Where-Object { $_.ResourceGroupName -eq $resourceGroupName }
if ($existingGroup) {
  throw "Resource group '$resourceGroupName' already exists. Inspect it before redeploying."
}

Write-Host 'Generating a temporary administrator password for the VMs.'
$bytes = New-Object byte[] 32
$random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try {
  $random.GetBytes($bytes)
  $adminPassword = 'Aa1!' + [Convert]::ToBase64String($bytes)
}
finally {
  $random.Dispose()
  [Array]::Clear($bytes, 0, $bytes.Length)
}

$deploymentParameters = @{
  Name = $deploymentName
  Location = $location
  TemplateFile = $templateFile
  TemplateParameterObject = @{ adminPassword = $adminPassword }
  DefaultProfile = $context
  ErrorAction = 'Stop'
}

try {
  Write-Host 'Previewing the deployment.'
  New-AzSubscriptionDeployment @deploymentParameters -WhatIf

  Write-Host 'Deploying the Module 05 demo. This can take several minutes.'
  $deployment = New-AzSubscriptionDeployment @deploymentParameters
  if ($deployment.ProvisioningState -ne 'Succeeded') {
    throw "Deployment did not succeed. Provisioning state: $($deployment.ProvisioningState)"
  }
  Write-Host "Deployment complete. Open resource group '$resourceGroupName'."
  $deployment.Outputs
}
finally {
  $deploymentParameters.TemplateParameterObject.Clear()
  $adminPassword = $null
}
