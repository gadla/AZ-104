<div dir="rtl" align="right">
<div dir="ltr" align="left">

# Module 05 Demo Guide: Administer Intersite Connectivity

Presentation: [AZ-104T00A-ENU-PowerPoint_05.pptx](./AZ-104T00A-ENU-PowerPoint_05.pptx).

This guide is for a dedicated, non-production Azure subscription. Deploy the lab once, then perform the demos in order.

Use `Deploy-M05-Demo.ps1`, `m05-main.bicep`, and `m05-resources.bicep` to prepare this guide. Demo 3 creates its private endpoint and DNS manually; do not run `m05-dns.bicep` for this guide. The older files are in the [legacy folder](./legacy). Its `deploy.ps1` and `main.bicep` are a separate demo and allow inbound SSH from the Internet; do not use them for this lab.

| Demo | Slides | What participants will see |
|---|---|---|
| 1. VNet peering | 6-10, 24-25 | Failed connectivity becomes successful after peering. |
| 2. Hub-and-spoke routing | 14-16, 24 | Two spoke VNets communicate through a Linux NVA after adding user-defined routes. |
| 3. Private endpoint and DNS | 18-20, 27 | Create a text file through the private endpoint IP, then read it using private DNS. |

Service endpoints, gateway transit, VPN and ExpressRoute are discussion topics rather than deployments. The Storage account uses private access only.

## Prepare the lab

**Demo sequence:** The hub and its peerings are prepared by the deployment. Create the direct peering in Demo 1, then replace that direct path with routing through the hub in Demo 2.

1. Confirm Azure PowerShell modules `Az.Accounts` and `Az.Resources` and the Bicep CLI are installed. The deployment requires permission to create a resource group, VM, network and Storage resources, and to create a role assignment on the demo Storage container. Demo 3 also requires permission to create a private endpoint and private DNS resources. Do not grant yourself additional permissions.
2. Check the active Azure PowerShell context with `Get-AzContext`. If needed, sign in with `Connect-AzAccount` and select the intended non-production subscription with `Set-AzContext -SubscriptionId <subscription-id>`. Do not connect this lab to production networks.
3. From the Module 05 directory, run:

   ```powershell
   .\Deploy-M05-Demo.ps1
   ```

   The script uses the current Azure PowerShell context, or starts sign-in when needed. It displays the selected subscription, previews the deployment, and creates `rg-az104-m05-demo` in West Europe. If that group already exists, it stops without deploying. It generates an administrator password in memory and does not save it; the demos use Run command instead of VM login. The Linux VM and its disk and public IP incur additional charges.
4. Wait for deployment to complete and all three VMs to show **Running**. The `validate-nva-forwarding` extension waits for cloud-init and checks both the active Linux forwarding setting and its persistent configuration. If either check fails, the deployment fails; inspect the extension status and `/var/log/cloud-init-output.log` before continuing. Under **Extensions + applications**, confirm **allow-lab-icmp** succeeded on both Windows VMs. Confirm the hub-to-spoke peerings are **Connected** in both directions.
5. In `rg-az104-m05-demo`, find the Storage account whose name begins with `m05priv`. Its remaining characters are generated because Storage account names must be globally unique. Public network access is disabled.

The deployment creates three VNets:

| Resource | VNet / subnet | VM private IP |
|---|---|---|
| `vm-m05-a` | `vnet-m05-a`: `10.50.0.0/16`, `snet-demo`: `10.50.1.0/24` | `10.50.1.4` |
| `vm-m05-b` | `vnet-m05-b`: `10.51.0.0/16`, `snet-demo`: `10.51.1.0/24` | `10.51.1.4` |
| `vm-m05-nva` | `vnet-m05-hub`: `10.52.0.0/16`, `snet-nva`: `10.52.1.0/24` | `10.52.1.4` |

Each spoke is already peered with the hub, with forwarded traffic allowed in both directions. The spokes are **not** directly peered at the start. The deployment also creates two empty route tables and associates one with each spoke subnet, plus a Storage account with public access disabled and an empty Blob container. The managed identity of `vm-m05-a` receives **Storage Blob Data Contributor** on that container only, so it can create and read the demo file; this role also permits deleting blobs in the container. The direct spoke peering, custom routes, private endpoint, and private DNS zone are left for the live demos. The Linux NVA has a public IP for outbound connectivity; the lab NSG denies inbound Internet traffic, including SSH. Do not rerun the initial deployment during the demos: it can reset manual changes.

![Direct peering between the two spokes](./Module-05-Direct-Peering.png)

## Demo 1: Connect VNets with peering

**Slides:** 10

1. Open **vm-m05-a > Run command > RunPowerShellScript**. Run:

   ```powershell
   Test-Connection -ComputerName 10.51.1.4 -Count 1
   ```

   The ping should not receive replies: the spokes are not directly peered, and their separate hub peerings are not transitive. Read the command output, not just the Run command status.
2. Open **vnet-m05-a > Peerings > Add**. Select `vnet-m05-b` as the remote VNet. Name the local peering `a-to-b` and the remote peering `b-to-a`.
3. Allow virtual network access in both directions. Leave forwarded traffic and gateway or route server options disabled. Create the peerings.
4. Open **Peerings** on both VNets and verify both links show **Connected**.
5. Repeat the ping from `vm-m05-a`:

   ```powershell
   Test-Connection -ComputerName 10.51.1.4 -Count 1
   ```

   It should now receive replies from `10.51.1.4`.
6. Open **nic-m05-a > Effective routes** and find the route to `10.51.0.0/16` with next hop **VNet peering**.

**Explain:** Peering connects non-overlapping VNets through the Azure backbone. It is not transitive, and a gateway is not required for this direct peering. A connected peering alone does not guarantee that NSGs or guest firewalls permit traffic.

![Hub-and-spoke routing through the Linux NVA](./Module-05-Hub-NVA.png)

## Demo 2: Route spoke traffic through a Linux NVA

**Slides:** 16

**Start state:** Demo 1 is complete and the direct spoke-to-spoke ping succeeds. The hub peerings, NVA forwarding and spoke route table associations were configured automatically during deployment.

1. Remove only the direct peering between the spokes: delete `a-to-b` on `vnet-m05-a` and `b-to-a` on `vnet-m05-b`. If the portal offers to delete the remote peering too, confirm both are removed. Leave `a-to-hub`, `b-to-hub`, `hub-to-a` and `hub-to-b` in place and verify that all four remain **Connected**.
2. Repeat the ping from `vm-m05-a` to `10.51.1.4`. It should fail. Each spoke can reach the hub, but peering is not transitive, so the hub does not automatically route traffic between the spokes.
3. Add the following routes under **Route tables > Routes > Add**. For each, use destination type **IP Addresses**, next hop type **Virtual appliance**, and next hop address `10.52.1.4`:

   | Route table | Route name | Destination prefix | Next hop |
   |---|---|---|---|
   | `rt-m05-a` | `to-spoke-b` | `10.51.0.0/16` | `10.52.1.4` |
   | `rt-m05-b` | `to-spoke-a` | `10.50.0.0/16` | `10.52.1.4` |

4. The route tables are already associated: `rt-m05-a` with `vnet-m05-a / snet-demo` and `rt-m05-b` with `vnet-m05-b / snet-demo`. Neither table is associated with the hub subnet. Both routes are needed for the request and return paths.
5. After the route updates finish, run the following in **vm-m05-a > Run command > RunPowerShellScript**:

   ```powershell
   Test-Connection -ComputerName 10.51.1.4 -Count 1
   ```

   Replies should now arrive. In **vm-m05-b > Run command > RunPowerShellScript**, test the reverse direction:

   ```powershell
   Test-Connection -ComputerName 10.50.1.4 -Count 1
   ```

   Read the ping output, not just the Run command status. If it fails, check both UDR associations, both effective routes, the four hub peering states and forwarded-traffic settings, NVA forwarding, VM state, and the lab ICMP firewall rules.
6. Restore the direct path: remove the subnet associations from `rt-m05-a` and `rt-m05-b`, then recreate the direct `a-to-b` and `b-to-a` peerings as in Demo 1. Wait until both are **Connected** and confirm the ping from A to B succeeds. Leave the hub peerings and route tables in place until cleanup.

**Explain:** Hub-and-spoke peering alone does not provide spoke-to-spoke transit. The UDR on each spoke sends packets destined for the other spoke to the Linux VM, whose Azure NIC and guest OS both permit forwarding. The route back through the NVA completes the connection. This VM demonstrates routing only; it is not a production firewall.

![Manual private endpoint and DNS demonstration](./Module-05-Private-Endpoint-DNS-Manual.svg)

## Demo 3: Storage private endpoint and DNS

**Slides:** 18

**Goal:** Create a private endpoint and use its private IP to create a text file containing the current UTC timestamp. Then create private DNS and read the file using the normal Storage hostname.

**Start state:** The Storage account and empty `demo` container exist, but no private endpoint or private DNS zone has been created for this demo. If an existing zone or automated policy already provides private DNS for this VNet, stop and inspect it instead of changing shared DNS resources.

1. **Find the Storage account.** In the Azure portal, open **Resource groups > rg-az104-m05-demo** and select the **Storage account** whose name starts with `m05priv`. Copy its complete name without a domain suffix. Each deployment generates a different name.
2. **Check public access.** In the Storage account menu, select **Security + networking > Networking > Public access**. Confirm public network access is **Disabled**. Leave it disabled throughout the demo.
3. **Create the private endpoint.** On the same **Networking** page, select **Private endpoints > Create private endpoint**. Complete the wizard:
   - **Basics:** Select the lab subscription and `rg-az104-m05-demo`; enter `pe-m05-blob` as the name and select **West Europe**, the same region as `vnet-m05-a`. Keep the suggested network interface name.
   - **Resource:** Select **Connect to an Azure resource in my directory**, the lab subscription, resource type **Microsoft.Storage/storageAccounts**, your `m05priv...` Storage account, and target subresource **blob**. If the Storage account is already selected, verify it and the **blob** subresource.
   - **Virtual Network:** Select `vnet-m05-a` and `snet-demo` (`10.50.1.0/24`). Select **Dynamically allocate IP address**. Leave the existing subnet network policy settings unchanged.
   - **DNS:** Set **Integrate with private DNS zone** to **No**. This is intentional: DNS will be created manually later.
   - Select **Review + create > Create**. Wait for deployment to complete.
4. **Record the endpoint's private IP.** Return to the Storage account's **Networking > Private endpoints** tab, refresh, and confirm `pe-m05-blob` has **Connection state: Approved**. Select its name, then on **Overview** open the linked **Network interface**. Note its **Private IP address**, which is in `10.50.1.0/24`; the exact address is assigned during endpoint creation.
5. **Create a text file through the endpoint IP.** Open **Resource groups > rg-az104-m05-demo > vm-m05-a > Operations > Run command > RunPowerShellScript**. Paste the entire script below. Replace both placeholders in the first two lines with the Storage account name from step 1 and endpoint IP from step 4, keeping the quotes. Select **Run** and wait for the output.

   ```powershell
   $account = "<storage-account-name>"
   $privateIp = "<private-endpoint-ip>"
   $storageHost = "$account.blob.core.windows.net"
   $tokenUri = "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F"
   $token = (Invoke-RestMethod -Uri $tokenUri -Headers @{ Metadata = "true" } -ErrorAction Stop).access_token
   $url = "https://${storageHost}/demo/hello.txt"
   $content = "Created via the private endpoint at $([DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm:ss')) UTC."
   & curl.exe --fail --silent --show-error --noproxy "*" `
       --resolve "${storageHost}:443:${privateIp}" `
       --request PUT `
       --header "Authorization: Bearer $token" `
       --header "x-ms-version: 2023-11-03" `
       --header "x-ms-date: $([DateTime]::UtcNow.ToString('R'))" `
       --header "x-ms-blob-type: BlockBlob" `
       --header "Content-Type: text/plain" `
       --data-binary $content `
       --output NUL --write-out "HTTP %{http_code}`n" $url
   if ($LASTEXITCODE -ne 0) { throw "Private endpoint upload failed. curl exit code: $LASTEXITCODE" }
   ```

   **Expected:** `HTTP 201` means `hello.txt` was created in the `demo` container with the current UTC timestamp. Read the script output, not just the Run command status. Rerunning this step overwrites the same demo file with a new timestamp.

   The test uses the VM's managed identity; the token is not displayed. `curl --resolve` connects to the private IP while retaining the Storage hostname for HTTPS and certificate validation. It does not change DNS or connect to the public Storage endpoint. A plain `https://<IP>` URL is not equivalent and can fail certificate validation.
6. **Create the private DNS zone.** In the portal search for **Private DNS zones**, open it, and select **Create**. Select the lab subscription and `rg-az104-m05-demo`; enter the exact name `privatelink.blob.core.windows.net`. Select **Review + create > Create**, wait for completion, and open the new zone.
7. **Link the zone to the VM's VNet.** In the private DNS zone, select **Virtual network links > Add**. Enter `link-m05-a`, select the lab subscription and `vnet-m05-a`, and leave **Enable auto registration** unchecked. Select **Create**, then wait for the link's **Link status** to show **Completed**.
8. **Add the endpoint's A record.** In the zone, select **Recordsets > Add** (or **+ Record set** on the overview). For **Name**, enter only the Storage account name from step 1, not the hostname or zone name. Select type **A** and enter the private endpoint IP from step 4. Keep the default TTL and select **Add** or **OK**. Confirm the record appears with the correct IP. This is a manually maintained record: if the endpoint is recreated with a different IP, update the record.
9. **Read the file using normal DNS.** Return to **vm-m05-a > Operations > Run command > RunPowerShellScript**. Paste the script below, replace both placeholders as in step 5, and select **Run**:

   ```powershell
   $account = "<storage-account-name>"
   $privateIp = "<private-endpoint-ip>"
   $storageHost = "$account.blob.core.windows.net"
   Clear-DnsClientCache
   $addresses = @(Resolve-DnsName -Name $storageHost -Type A -ErrorAction Stop |
       Where-Object Type -eq A | Select-Object -ExpandProperty IPAddress -Unique)
   "DNS A records: $($addresses -join ', ')"
   if ($addresses.Count -ne 1 -or $addresses[0] -ne $privateIp) {
       throw "DNS does not resolve exclusively to the private endpoint IP; no Storage request was sent."
   }

   $tokenUri = "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https%3A%2F%2Fstorage.azure.com%2F"
   $token = (Invoke-RestMethod -Uri $tokenUri -Headers @{ Metadata = "true" } -ErrorAction Stop).access_token
   $url = "https://${storageHost}/demo/hello.txt"
   & curl.exe --fail --silent --show-error --noproxy "*" `
       --header "Authorization: Bearer $token" `
       --header "x-ms-version: 2023-11-03" `
       --header "x-ms-date: $([DateTime]::UtcNow.ToString('R'))" `
       --write-out "`nHTTP %{http_code}`n" $url
   if ($LASTEXITCODE -ne 0) { throw "Blob read failed. curl exit code: $LASTEXITCODE" }
   ```

   **Expected:** DNS returns the endpoint IP recorded in step 4, followed by the text and UTC timestamp written in step 5, and **HTTP 200**. This request uses normal DNS, without `--resolve`. The script stops before making the Storage request if DNS does not return the expected private IP. No Storage keys are needed.
10. **If the result differs:** If the upload is denied, check that the endpoint is **Approved**, the IP is correct, and the VM identity's **Storage Blob Data Contributor** role assignment has propagated. If normal DNS does not return the endpoint IP, verify the record name, IP, and completed VNet link, then rerun the read script; it clears the VM's DNS cache. Inspect any curl error or HTTP status in the Run command output.

**Explain:** The private endpoint provides the network path; DNS makes the normal Storage hostname resolve to that path without a client-side override. The connection uses the original hostname and the VM's managed identity. Public network access remains disabled throughout.

## Cleanup

1. Verify the active subscription and inspect all resources in `rg-az104-m05-demo`. Do not delete resources you did not create for this lab.
2. Delete `rg-az104-m05-demo` only if it contains only this lab's resources. Wait for deletion to finish before redeploying.
3. Leave any shared or automatically created `NetworkWatcherRG` and its Network Watcher untouched.

## Microsoft references

- [Virtual network peering](https://learn.microsoft.com/azure/virtual-network/virtual-network-peering-overview)
- [Virtual network traffic routing](https://learn.microsoft.com/azure/virtual-network/virtual-networks-udr-overview)
- [Route traffic through a virtual appliance](https://learn.microsoft.com/azure/virtual-network/tutorial-create-route-table)
- [Virtual network service endpoints](https://learn.microsoft.com/azure/virtual-network/virtual-network-service-endpoints-overview)
- [Private endpoints](https://learn.microsoft.com/azure/private-link/private-endpoint-overview)

</div>
</div>
