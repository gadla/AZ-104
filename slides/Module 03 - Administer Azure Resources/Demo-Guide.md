# Module 03 - Demo Guide: Administer Azure Resources

Presentation: [AZ-104T00A-ENU-PowerPoint_03.pptx](./AZ-104T00A-ENU-PowerPoint_03.pptx).

This English-language guide is for instructors to demonstrate the activities and for participants to repeat them in a dedicated non-production tenant and subscription they control. The previous guide is preserved as [Demo-Guide-Old.md](./Demo-Guide-Old.md). Use this file as the current guide.

## Before you begin

- Confirm the active tenant and subscription in **Azure portal > Settings > Directories + subscriptions**. Before using Azure CLI, verify that it uses the same tenant and subscription as Azure PowerShell.
- Use a dedicated, non-production subscription. The guide creates one resource group and two empty Storage accounts. Storage costs may apply while the accounts exist.
- The resource group name is fixed as `rg-az104-m03-guide`. If it already exists, stop and inspect it. Do not reuse or delete an object you did not create.
- Storage account names must be globally unique. The deployment steps generate random names for that reason. This is separate from the resource group name.
- `Storage.json` fixes the location to `israelcentral`; it has no location parameter. Create the demo resource group in that region for the JSON deployment. If that region is unavailable to your subscription, skip the JSON deployment and use the Bicep template in an available region.
- The templates are basic teaching examples, not production-hardened configurations. Do not upload data, share access keys, create SAS tokens, or enable public blob access.
- The existing `Demo.ps1` uses fixed resource and storage account names, deletes one account with `-Force`, leaves other deployed accounts, and does not verify Azure CLI context. It also refers to lowercase template filenames, which may fail in case-sensitive Cloud Shell. Do not run it in full. Follow the isolated steps in this guide instead.
- At the end, verify the resource group contains only demo resources, then delete it to remove the Storage accounts and deployments.

## Demo 1: Azure administration tools

**Slides:** 9 · **Mode:** read-only

1. In the Azure portal, open **All services**, find **Resource groups**, and add it to **Favorites**. Optionally show a personal theme setting. Do not publish a shared dashboard.
2. Open **Cloud Shell** and select **PowerShell**. If prompted to initialize storage, use an ephemeral or no-storage option if available. Otherwise, use only a pre-provisioned Cloud Shell storage account and do not delete it.
3. Run read-only commands to inspect the available tools:

   ```powershell
   # Find installed versions of Azure PowerShell's account module.
   Get-Module -ListAvailable Az.Accounts

   # Find a resource group command and show examples of how to use it.
   Get-Command Get-AzResourceGroup
   Get-Help Get-AzResourceGroup -Examples

   # Show help for the equivalent Azure CLI command.
   az group list --help
   ```

4. If Microsoft Copilot in Azure is available and approved for your environment, ask it to explain the difference between ARM JSON and Bicep. Do not ask it to execute actions or provide it with tenant data, source code, or secrets.
5. If Copilot is unavailable, skip it. It is not required for the module.

**Check:** PowerShell and Azure CLI help is available. If Copilot is used, it provides an explanation only and does not perform an action.

## Demo 2: Create and inspect a resource group with Azure PowerShell

**Slides:** 9 · **Mode:** create one dedicated resource group with Azure PowerShell

1. In a local PowerShell terminal, reuse the current Azure PowerShell context if one exists. If there is no context, sign in and use the selected context to populate the tenant and subscription IDs. Cloud Shell is already authenticated, so do not sign in again there. Do not share these identifiers.

   ```powershell
   # Check the current Azure PowerShell context and sign in if needed.
   $context = Get-AzContext
   if (-not $context -or -not $context.Tenant -or -not $context.Subscription) {
       Connect-AzAccount
       $context = Get-AzContext
   }

   # Stop if sign-in did not provide a tenant and subscription.
   if (-not $context -or -not $context.Tenant -or -not $context.Subscription) {
       throw "Azure PowerShell has no tenant and subscription context. Sign in and select a subscription."
   }

   # Select and display the tenant and subscription from the context.
   $tenantId = $context.Tenant.Id
   $SubscriptionId = $context.Subscription.Id
   Set-AzContext -Tenant $tenantId -SubscriptionId $SubscriptionId

   Get-AzContext | Select-Object Tenant, Subscription
   ```

2. Verify privately that PowerShell points to the intended tenant and subscription. Do not continue if the context is wrong.
3. Confirm the resource group does not already exist, then create it in `israelcentral` and add a tag:

   ```powershell
   # Stop if a resource group with the demo name already exists.
   $rg = "rg-az104-m03-guide"
   if (Get-AzResourceGroup -Name $rg -ErrorAction SilentlyContinue) {
       throw "The demo resource group already exists. Stop and inspect it."
   }

   # Create the resource group and add a tag to identify the demo.
   New-AzResourceGroup -Name $rg -Location "israelcentral" `
       -Tag @{ DemoOwner = "AZ104-M03" }

   # Display the resource group's details.
   Get-AzResourceGroup -Name $rg |
       Select-Object ResourceGroupName, Location, ResourceId, Tags
   ```

4. In the portal, open the demo resource group and verify that the `DemoOwner` tag appears.

**Check:** The resource group ID, location, and `DemoOwner` tag are visible in Azure PowerShell and the portal.

**Key point:** Azure PowerShell returns objects while managing Azure resources through Azure Resource Manager. Authentication does not grant additional permissions.

## Demo 3: Deploy ARM JSON and Bicep templates

**Slides:** 15 · **Mode:** validate, preview, then deploy two empty Storage accounts in separate parts

**Requirements:** Demo 2 completed in the same tenant and subscription. Contributor access to the demo resource group and the Storage resource provider registered. Do not register providers or elevate permissions for the class.

### Part 1: ARM JSON template

1. In PowerShell, navigate to the Module 03 directory in your checkout and confirm the JSON template is present:

   ```powershell
   # Choose the demo resource group and check that the ARM template exists.
   $rg = "rg-az104-m03-guide"
   Get-Item .\Storage.json
   ```

   In Cloud Shell, upload `Storage.json`. Do not upload or run `Demo.ps1`.

2. Generate a globally unique Storage account name and check availability:

   ```powershell
   # Add a random suffix to make the storage account name unique.
   $token = [guid]::NewGuid().ToString("N").Substring(0,8)
   $jsonName = "az104m03j$token"

   # Check whether Azure can use this name.
   Get-AzStorageAccountNameAvailability -Name $jsonName
   ```

   Continue only if the result shows `NameAvailable` as `True`. If the name is unavailable, generate a new token and check again.

3. Validate and preview the JSON deployment. `Storage.json` pins the location to `israelcentral`, so the resource group must also be in that region.

   ```powershell
   # Set the template parameter and check whether the deployment is valid.
   $jsonParameters = @{ storageAccountName = $jsonName }
   Test-AzResourceGroupDeployment -ResourceGroupName $rg `
       -TemplateFile .\Storage.json -TemplateParameterObject $jsonParameters

   # Preview the changes without creating resources.
   New-AzResourceGroupDeployment -ResourceGroupName $rg `
       -TemplateFile .\Storage.json -TemplateParameterObject $jsonParameters `
       -Mode Incremental -WhatIf
   ```

   The preview should show creation of only the demo Storage account. Stop if it shows an unexpected change.

4. Deploy the JSON template and verify the result:

   ```powershell
   # Deploy the ARM template to the demo resource group.
   New-AzResourceGroupDeployment -Name "m03-json-demo" `
       -ResourceGroupName $rg -TemplateFile .\Storage.json `
       -TemplateParameterObject $jsonParameters -Mode Incremental

   # Display the deployed storage account's details.
   Get-AzStorageAccount -ResourceGroupName $rg -Name $jsonName |
       Select-Object StorageAccountName, Location, Kind, ProvisioningState
   ```

**Check:** The deployment succeeds and the account is `StorageV2` with `Standard_LRS`. No containers or user data are created.

**Important:** `Storage.json` is fixed to `israelcentral`; do not pass an invented location parameter. If the location is unavailable, skip this part and use Bicep in the resource group's region.

### Part 2: Bicep template

**Additional requirements:** Bicep CLI is available, and Azure CLI is authenticated and points to the same tenant and subscription as Azure PowerShell.

1. In PowerShell, navigate to the Module 03 directory in your checkout and confirm the Bicep template is present:

   ```powershell
   # Choose the demo resource group and check that the Bicep template exists.
   $rg = "rg-az104-m03-guide"
   Get-Item .\Storage.bicep
   ```

   In Cloud Shell, upload `Storage.bicep`. Do not upload or run `Demo.ps1`.

2. Generate a globally unique Storage account name and check availability:

   ```powershell
   # Add a random suffix to make the storage account name unique.
   $token = [guid]::NewGuid().ToString("N").Substring(0,8)
   $bicepName = "az104m03b$token"

   # Check whether Azure can use this name.
   az storage account check-name --name $bicepName -o json
   ```

   Continue only if the result shows `nameAvailable` as `true`. If the name is unavailable, generate a new token and check again.

3. Before using Bicep, check that the CLI is available:

   ```powershell
   # Check the installed Bicep version.
   az bicep version
   ```

   Validate and preview the Bicep deployment:

   ```powershell
   # Check whether the Bicep deployment is valid.
   az deployment group validate --resource-group $rg `
       --template-file .\Storage.bicep `
       --parameters "storageAccountName=$bicepName"

   # Preview the changes without creating resources.
   az deployment group what-if --resource-group $rg `
       --template-file .\Storage.bicep `
       --parameters "storageAccountName=$bicepName" --mode Incremental
   ```

   Stop if the preview shows unexpected resources or changes.

4. Deploy Bicep and verify the result:

   ```powershell
   # Deploy the Bicep template to the demo resource group.
   az deployment group create --name "m03-bicep-demo" `
       --resource-group $rg --template-file .\Storage.bicep `
       --parameters "storageAccountName=$bicepName" --mode Incremental

   # Display the deployed storage account's details.
   az storage account show --resource-group $rg --name $bicepName `
       --query "{name:name,location:location,kind:kind,sku:sku.name,state:provisioningState}" -o json
   ```

5. In **Resource group > Deployments**, review `m03-bicep-demo`. If you also completed Part 1, review `m03-json-demo` and compare the locations. The JSON template uses its fixed location; Bicep uses the resource group's location.
6. Optional, without another deployment, display the ARM JSON generated from Bicep:

   ```powershell
   # Show the ARM JSON generated from the Bicep template.
   bicep build .\Storage.bicep --stdout
   ```

**Check:** The deployment succeeds and the account is `StorageV2` with `Standard_LRS`. No containers or user data are created.

**Key point:** ARM JSON and Bicep describe deployments declaratively. Bicep is converted to ARM JSON for deployment. A successful validation does not guarantee deployment success.

## Demo 4: Review deployments, export, and Quickstart templates

**Slides:** 13–17, 20–21 · **Mode:** read-only

1. Open **Resource group > Deployments > m03-json-demo > Template**. Identify `$schema`, `parameters`, `variables`, and `resources`. Show only the demo account name.
2. Open **Deployments > m03-bicep-demo > Template** and inspect the ARM JSON generated from Bicep.
3. Open the demo Storage account and select **Automation > Export template**. Review the export in the portal. If you download it, save it outside the repository and do not overwrite `Storage.json`.
4. Compare the original template with the export. An export is not a data backup and may not reproduce every resource configuration. Do not export production resources or share templates before reviewing them for sensitive information.
5. Open [Azure Quickstart templates](https://azure.microsoft.com/en-us/resources/templates/) and find a simple Storage account example. Review its README, resources, parameters, license, region, and SKU. You may open the deployment wizard to **Review**, but do not deploy another template in this demo.

**Check:** The deployment records show the original ARM JSON and the JSON generated from Bicep. The resource group's resource list has not changed during this read-only demo.

## Final cleanup

1. Confirm Azure PowerShell and Azure CLI still target the demo tenant and subscription.
2. Review `rg-az104-m03-guide` in the portal. Confirm it contains only the resource group, Storage accounts, and deployments created for this guide.
3. Delete the dedicated resource group with confirmation:

   ```powershell
   # Delete the demo resource group and its resources after confirmation.
   Remove-AzResourceGroup -Name $rg
   ```

   Confirm deletion in the portal. Do not use `-Force` or delete pre-existing Cloud Shell storage.

## References

- [Azure Cloud Shell](https://learn.microsoft.com/en-us/azure/cloud-shell/overview)
- [Microsoft Copilot in Azure capabilities](https://learn.microsoft.com/en-us/azure/copilot/capabilities)
- [Azure PowerShell context persistence](https://learn.microsoft.com/en-us/powershell/azure/context-persistence)
- [Manage Azure CLI subscriptions](https://learn.microsoft.com/en-us/cli/azure/manage-azure-subscriptions-azure-cli)
- [ARM template what-if](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/deploy-what-if)
- [Deploy Bicep with Azure CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/deploy-cli)
- [Export ARM templates in the portal](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/export-template-portal)
- [Deploy a Quickstart template](https://learn.microsoft.com/en-us/azure/azure-resource-manager/templates/deploy-portal)
