$context = Get-AzContext
if (-not $context -or -not $context.Tenant -or -not $context.Subscription) {
    Connect-AzAccount
    $context = Get-AzContext
}
if (-not $context -or -not $context.Tenant -or -not $context.Subscription) {
    throw "Azure PowerShell has no tenant and subscription context. Sign in and select a subscription."
}

$tenantId = $context.Tenant.Id
$SubscriptionId = $context.Subscription.Id
Set-AzContext -Tenant $tenantId -SubscriptionId $SubscriptionId

Get-AzContext | Select-Object Tenant, Subscription


$rg = "rg-az104-m03-guide"
if (Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue) {
    throw "The demo resource group already exists. Stop and inspect it."
}

New-AzResourceGroup -Name $rg -Location "israelcentral" `
    -Tag @{ DemoOwner = "AZ104-M03" }

Get-AzResourceGroup -Name $rg |
    Select-Object ResourceGroupName, Location, ResourceId, Tags


    $rg = "rg-az104-m03-guide"
if (Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue) {
    throw "The demo resource group already exists. Stop and inspect it."
}

New-AzResourceGroup -Name $rg -Location "israelcentral" `
    -Tag @{ DemoOwner = "AZ104-M03" }

Get-AzResourceGroup -Name $rg |
    Select-Object ResourceGroupName, Location, ResourceId, Tags
