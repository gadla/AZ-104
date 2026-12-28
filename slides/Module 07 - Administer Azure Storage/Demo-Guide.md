# Module 07 Demo Guide: Administer Azure Storage

Presentation: [AZ-104T00A-ENU-PowerPoint_07.pptx](./AZ-104T00A-ENU-PowerPoint_07.pptx).

The four demos use one storage account and build on each other. Create the account and its private endpoints in Demo 1, then reuse them for the remaining demos. Storage public network access remains disabled.

| Demo | Slide | What you will demonstrate |
|---|---|---|
| 1. Storage account | 13 | Create the account, private endpoints, DNS, and permissions. |
| 2. Blob storage | 22 | Create a container, upload a blob, and review tiers and lifecycle. |
| 3. Storage security | 30 | Generate and test a read-only shared access signature (SAS). |
| 4. Azure Files | 43 | Create a file share, upload a file, and review connection options. |

![Four Module 7 storage demos and their dependencies](./Module-07-Storage-Demo-Flow.svg)

Slides 45-47 describe a separate [hands-on lab](https://microsoftlearning.github.io/AZ-104-MicrosoftAzureAdministrator/Instructions/Labs/LAB_07-Manage_Azure_Storage.html).

## Prepare the lab

![Private storage lab topology with the Windows VM and private endpoints](./Module-07-Private-Storage-Topology.svg)

1. Use a non-production Azure subscription in **West Europe**. The deploying administrator needs permission to create resources and assign roles at the VM and storage account scopes.
2. Install Azure PowerShell modules `Az.Accounts` and `Az.Resources` and the Bicep CLI. Defender for Servers Plan 2 and permission to configure and request just-in-time (JIT) access are required for the VM connection.
3. Choose a globally unique storage account name, for example `az104m07` followed by unique lowercase letters or digits. Use 3-24 characters, with no hyphens. Record the name for the demos below.
4. Choose a standard Microsoft Entra user in the subscription's tenant, not a guest. This is the demo user who will sign in to the VM and access storage.
5. For RDP access, use Windows 10 version 20H1 or later or Windows 11, registered with, joined to, or hybrid joined to the same Microsoft Entra tenant. The VM needs access to Azure Instance Metadata Service and outbound HTTPS to `enterpriseregistration.windows.net`, `login.microsoftonline.com`, and `pas.windows.net`. Your organization's device registration and Conditional Access policies also apply.
6. The VM, public IP, private endpoints, storage, transactions, and retained deleted data can incur charges.

### Deploy the lab

Select the intended Azure tenant and subscription, then run the script from the folder containing `Deploy-Module07Lab.ps1` and `m07-lab-preparation.bicep`:

```powershell
.\Deploy-Module07Lab.ps1 -AdminPassword (Read-Host "Local VM administrator password" -AsSecureString)
```

The script stops if resources with the lab names already exist. After deployment, restart the VM.

## Demo 1: Create a storage account

**Slide:** 14

**Goal:** Create a general-purpose storage account and review its redundancy, access, and network settings.

Demo 1 ends after configuring the account, private endpoints, DNS, and permissions. Create the blob container in Demo 2.

### Create the account

Use the deploying administrator's portal session on your computer to create the account and assign roles. The demo user signed in to the VM does not need permission to create the account.

1. Search for **Storage accounts** and select **Create**.
2. On **Basics**, enter:

   | Setting | Value |
   |---|---|
   | Subscription | Your selected lab subscription |
   | Resource group | `rg-az104-m07-demo` |
   | Storage account name | Your globally unique name |
   | Region | **West Europe** |
   | Primary service, if shown | **Azure Blob Storage or Azure Data Lake Storage** |
   | Primary workload, if shown | Leave unselected |
   | Performance | **Standard** |
   | Redundancy | **Locally-redundant storage (LRS)** |

   The portal may initially show **Geo-redundant storage (GRS)**. Open the **Redundancy** dropdown and change it to **LRS** for this lab. The read-access and geo-priority replication options shown under GRS do not apply to LRS.

3. On **Advanced**, leave hierarchical namespace disabled. Select **Hot** as the default blob access tier if shown.
4. On **Networking**, set **Public network access** to **Disabled**. The private endpoints are created after the account.
5. On **Data protection**, enable blob soft delete and container soft delete with `7` days of retention. If the file share soft delete option is shown, enable it for `7` days; otherwise configure it in Demo 4.
6. On **Security**, configure:

   | Setting | Value |
   |---|---|
   | Require secure transfer for REST API operations | Checked |
   | Allow enabling anonymous access on individual containers | Unchecked |
   | Enable storage account key access | Checked |
   | Default to Microsoft Entra authorization in the Azure portal | Checked |
   | Minimum TLS version | **Version 1.2** |
   | Permitted scope for copy operations (Preview), if shown | **From any storage account** |
   | Enable Defender for Storage | Leave unchecked unless required by policy |

   If **Default to Microsoft Entra authorization in the Azure portal** is unchecked, select it. If it is unavailable, choose **Microsoft Entra user account** when browsing data in the portal. Some portal versions place these settings on **Advanced** instead.

7. Select **Review + create > Create**. Wait for the deployment to succeed and select **Go to resource**.

### Create private endpoints

Create separate private endpoints because Blob and File are different storage subresources.

1. Open the storage account's **Networking > Private endpoint connections > + Private endpoint**. On **Basics**, select the lab subscription and `rg-az104-m07-demo`, name the endpoint `pe-m07-blob`, and select **West Europe**.
2. On **Resource**, select the storage account and target subresource **blob**. On **Virtual Network**, select `vnet-m07-demo` and `snet-private-endpoints`, with a dynamically allocated private IP.
3. On **DNS**, enable integration with a private DNS zone. Select or create `privatelink.blob.core.windows.net` and link it to `vnet-m07-demo`. Review and create the endpoint.
4. Repeat for `pe-m07-file`, selecting target subresource **file** and private DNS zone `privatelink.file.core.windows.net`. Use the same VNet and endpoint subnet.
5. Wait for both deployments and confirm their connection status is **Approved**. In each endpoint's **DNS configuration**, note the private IP. Both IPs should be in `10.70.2.0/24`.
6. In PowerShell **inside `vm-m07-demo`**, replace `<storage-account>` with your account name and run:

   ```powershell
   Resolve-DnsName "<storage-account>.blob.core.windows.net" -Type A
   Resolve-DnsName "<storage-account>.file.core.windows.net" -Type A
   ```

   Confirm each name resolves to the corresponding private endpoint IP. Use the normal storage hostnames; private DNS directs them to the private endpoints.

### Assign storage access to the demo user

Using the deploying administrator's portal session, grant the same Entra user who signed in to the VM access at the storage account scope:

1. Open the storage account's **Access control (IAM) > Add > Add role assignment**.
2. On the **Role** tab, select **Privileged administrator roles**, then select the role named exactly **Contributor** and select **Next**. Under **Members**, choose **User, group, or service principal**, select the demo user, and select **Review + assign**. This grants management access at the storage account scope.
3. Repeat to assign **Storage Blob Data Contributor** to the same user. Search for it under **Job function roles**. This also permits requesting a user delegation key for the SAS demo.
4. Repeat to assign **Storage File Data Privileged Contributor** to the same user for portal file operations.
5. Wait for the role assignments to propagate. In the demo user's browser on the VM, refresh the portal and open the storage account. When browsing blob or file data, select **Microsoft Entra user account** as the authentication method.

**Explain:** Contributor alone does not grant Microsoft Entra data-plane permissions. It can allow retrieval of account keys, which can provide data access if shared key access is enabled. This demo uses Entra authorization and the separate data roles instead.

## Demo 2: Configure Blob Storage

**Slide:** 23

**Goal:** Upload a private blob, review its access tiers, and configure a lifecycle rule based on last access.

### Create a container and upload a blob

On `vm-m07-demo`, create `demo07.txt` containing `Azure Storage demo`.

1. In the browser on `vm-m07-demo`, open the storage account and go to **Data storage > Containers > + Container**.
2. Enter `classroom`, leave anonymous access disabled, and select **Create**.
3. Open `classroom`. Confirm the authentication method is **Microsoft Entra user account**.
4. Select **Upload**, choose `demo07.txt`, and upload it as a block blob in the **Hot** tier.
5. Open the blob and review its name, size, access tier, and URL. Download it through the authenticated portal and confirm it contains `Azure Storage demo`.

### Review the blob's access tier

Perform these steps in the browser **inside `vm-m07-demo`**, signed in as the demo user. They access blob data through the private endpoint and require the **Storage Blob Data Contributor** role.

1. In the storage account, open **Data storage > Containers > classroom**. Above the blob list, confirm **Authentication method: Microsoft Entra user account**. The **Switch to Access key** link indicates that Entra is currently selected; do not select it.
2. Select `demo07.txt`, then select **Change tier** and review **Hot**, **Cool**, **Cold**, and **Archive**. Cool, Cold, and Archive have minimum retention periods and may incur early deletion charges.
3. Select **Cancel** without changing the tier. The blob remains in **Hot**.

### Configure lifecycle management

These are storage account management settings. You can use the portal on your computer or on the VM, signed in as a user with **Contributor** on the storage account. A private endpoint is not required for this management operation.

1. In the Azure portal, open **Storage accounts** and select your demo storage account.
2. In the storage account's left menu, under **Data management**, select **Lifecycle management**.
3. Select **Enable access tracking** and save or confirm if prompted.
4. Select **Add a rule**. On **Details**, name it `demo07-cool-after365`, set the rule scope to **Limit blobs with filters**, and select **Block blobs**.
5. On **Base blobs**, select **Last accessed**, enter `365` under **More than (days ago)**, and select **Move to cool storage**. Do not configure deletion or other actions.
6. On **Filter set**, add the blob prefix `classroom/` to limit the rule to that container.
7. Select **Add**. In the rule list, show that the new rule is enabled.

The rule moves matching blobs to Cool after more than 365 days since their last access. Last access can be updated by reads or writes; it is not a read-only measure. Access tracking can incur transaction charges, and lifecycle processing runs asynchronously. The demo does not wait a year or demonstrate a completed tier change.

**Expected:** Access tracking is enabled, and the enabled lifecycle rule targets block blobs in `classroom/` that have not been accessed for more than 365 days.

## Demo 3: Configure storage security

**Slide:** 30

**Goal:** Generate a short-lived, read-only SAS for one blob and test delegated access.

1. In `classroom`, open `demo07.txt`. Confirm you can access it in the portal using your Microsoft Entra account.
2. On `vm-m07-demo`, copy the blob's ordinary URL, without a SAS. Open it in an InPrivate or Incognito browser window on the VM. The private blob should not be returned without authorization.
3. Return to the blob and select **Generate SAS**. Configure:

   | Setting | Value |
   |---|---|
   | Signing method | **User delegation key** |
   | Permissions | **Read** only |
   | Start time | A few minutes before the current time |
   | Expiry time | Approximately 15 minutes from now |
   | Allowed protocols | **HTTPS only** |

4. Generate the blob SAS URL. Open it in a new InPrivate or Incognito window on the VM and verify that the blob can be read or downloaded through the Blob private endpoint.
5. Compare this with the ordinary URL from step 2. The SAS grants the specified delegated access until it expires; it does not provide a network route to the private endpoint.
6. Close the private window and allow the SAS to expire. Do not paste the SAS URL into the guide, chat, or a repository.

**Explain:** A SAS is a bearer credential with limited scope, permissions, and lifetime. A user delegation SAS is signed using a key obtained through Microsoft Entra authorization. A stored access policy applies to service SAS, not user delegation SAS.

**Troubleshooting:** For `403`, check the SAS times and the storage account-scoped blob role. If the storage endpoint cannot be reached, check private DNS, the approved endpoint, and the VM's network path. Do not enable public storage access or switch to an account key to bypass the issue.

## Demo 4: Configure Azure Files

**Slide:** 43

**Goal:** Create an SMB file share, upload a file, and review its connection options.

### Create the file share

1. In the browser on `vm-m07-demo`, open the storage account and select **Data storage > File shares** or **Classic file shares**.
2. Select **+ File share** or **+ Classic file share** and create:

   | Setting | Value |
   |---|---|
   | Name | `demo-share` |
   | Protocol | **SMB**, if prompted |
   | Billing / tier | Standard pay-as-you-go / **Transaction optimized**, if available |
   | Quota | `5 GiB`, if the selected billing model supports it |

   If only a provisioned model is offered, review the minimum provisioned size and cost before creating the share.
3. Open `demo-share > Browse`. Select **Microsoft Entra user account** as the authentication method.
4. On the VM, create a local file named `demo07-files.txt` containing `Azure Files demo`. Upload it to the share and confirm it appears in the file list.

### Review the connection options

1. In `demo-share`, select **Connect** and review the Windows connection and authentication options.
2. Explain that SMB mapping requires TCP port `445`, a network path to the File endpoint, and an appropriate authentication configuration. Identity-based SMB access must be configured separately from portal access.
3. Close the pane without mapping the share. Do not display or copy a script containing a storage account key.

**Explain:** Portal browsing uses REST over HTTPS; it does not demonstrate an SMB connection.

**Optional:** Open **Storage browser** in the portal and show the container and file share. The standalone Azure Storage Explorer and AzCopy are additional management tools; no installation is needed for this demo.

## Cleanup

1. Disable and remove the lifecycle rule if it remains. Allow the short-lived SAS to expire.
2. On `vm-m07-demo`, run `dsregcmd /status` and record the **DeviceId** under **Device Details**. Close the RDP session.
3. In the Azure portal, inspect `rg-az104-m07-demo` and confirm it contains only resources created for this demo. Delete the resource group and wait for deletion to complete. If a lock or retention policy prevents deletion, resolve that separately rather than changing unrelated resources.
4. Open **Microsoft Entra ID > Devices > All devices** and find `vm-m07-demo`. Confirm its **Device ID** matches the ID recorded from the VM, then delete that device entry. If you cannot confirm the match, do not delete the entry.
5. Remove any local demo files you no longer need.

## Microsoft references

- [Create a storage account](https://learn.microsoft.com/azure/storage/common/storage-account-create)
- [Storage private endpoints](https://learn.microsoft.com/azure/storage/common/storage-private-endpoints)
- [Defender for Cloud just-in-time VM access](https://learn.microsoft.com/azure/defender-for-cloud/enable-just-in-time-access)
- [Blob lifecycle management](https://learn.microsoft.com/azure/storage/blobs/lifecycle-management-overview)
- [Shared access signatures](https://learn.microsoft.com/azure/storage/common/storage-sas-overview)
- [Authorize Azure Files data access in the portal](https://learn.microsoft.com/azure/storage/files/authorize-data-operations-portal)
- [Connect to an SMB file share from Windows](https://learn.microsoft.com/azure/storage/files/storage-how-to-use-files-windows)
