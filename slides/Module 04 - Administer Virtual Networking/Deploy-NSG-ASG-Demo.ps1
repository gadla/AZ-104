# Older versions drop the empty passphrase argument passed to ssh-keygen.
#Requires -Version 7.3

$ErrorActionPreference = 'Stop'

$resourceGroupName = 'rg-az104-m04-nsg-asg-demo'
$deploymentName = 'm04-nsg-asg-demo'
$location = 'westeurope'
$templateFile = Join-Path $PSScriptRoot 'main.bicep'

if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
  throw 'Azure CLI is required. Install it, then run this script again.'
}

if (-not (Test-Path $templateFile)) {
  throw "Bicep template not found: $templateFile"
}

$accountJson = & az account show --only-show-errors --output json 2>$null
if ($LASTEXITCODE -ne 0) {
  Write-Host 'Azure CLI is not signed in. Starting Azure sign-in.'
  & az login --only-show-errors --output none
  if ($LASTEXITCODE -ne 0) {
    throw 'Azure CLI sign-in failed.'
  }

  $accountJson = & az account show --only-show-errors --output json 2>$null
  if ($LASTEXITCODE -ne 0) {
    throw 'Could not read the active Azure subscription.'
  }
}

$account = $accountJson | ConvertFrom-Json
if (-not $account.id) {
  throw 'Azure CLI did not return an active subscription.'
}

Write-Host "Active subscription: $($account.name) ($($account.id))"

$resourceGroupExists = & az group exists --name $resourceGroupName --subscription $account.id --output tsv
if ($LASTEXITCODE -ne 0) {
  throw 'Could not check whether the demo resource group already exists.'
}
if ($resourceGroupExists.Trim() -eq 'true') {
  throw "Resource group '$resourceGroupName' already exists. Inspect it before redeploying."
}

if (-not (Get-Command ssh-keygen -ErrorAction SilentlyContinue)) {
  throw 'OpenSSH ssh-keygen is required to create the temporary VM key.'
}

$temporaryKeyPath = Join-Path $env:TEMP "az104-m04-demo-$([guid]::NewGuid().ToString('N'))"
$temporaryPublicKeyPath = "$temporaryKeyPath.pub"

try {
  & ssh-keygen -q -t ed25519 -N '' -f $temporaryKeyPath -C 'az104-m04-demo'
  if ($LASTEXITCODE -ne 0) {
    throw 'Temporary SSH key creation failed.'
  }

  $sshPublicKey = (Get-Content $temporaryPublicKeyPath -Raw).Trim()
  if ($sshPublicKey -notmatch '^ssh-ed25519\s+[A-Za-z0-9+/=]+(?:\s+.*)?$') {
    throw 'The temporary SSH public key is not a valid Ed25519 public key.'
  }

  $deploymentParameters = "adminSshPublicKey=$sshPublicKey"
  $whatIfArguments = @(
    'deployment', 'sub', 'what-if',
    '--name', $deploymentName,
    '--location', $location,
    '--subscription', $account.id,
    '--template-file', $templateFile,
    '--parameters', $deploymentParameters,
    '--only-show-errors'
  )

  Write-Host 'Previewing the deployment.'
  & az @whatIfArguments
  if ($LASTEXITCODE -ne 0) {
    throw 'Deployment preview failed.'
  }

  $deploymentArguments = @(
    'deployment', 'sub', 'create',
    '--name', $deploymentName,
    '--location', $location,
    '--subscription', $account.id,
    '--template-file', $templateFile,
    '--parameters', $deploymentParameters,
    '--only-show-errors'
  )

  Write-Host 'Preview succeeded. Deploying the Module 04 NSG and ASG demo.'
  & az @deploymentArguments
  if ($LASTEXITCODE -ne 0) {
    throw 'The demo deployment failed. Review the Azure CLI error before retrying.'
  }
}
finally {
  foreach ($keyFile in @($temporaryKeyPath, $temporaryPublicKeyPath)) {
    if (Test-Path $keyFile) {
      Remove-Item -LiteralPath $keyFile -Force
    }
  }
}
