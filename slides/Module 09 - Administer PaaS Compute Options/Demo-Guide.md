# Module 09 Demo Guide: Administer PaaS Compute Options

Presentation: [AZ-104T00A-ENU-PowerPoint_09.pptx](./AZ-104T00A-ENU-PowerPoint_09.pptx).

The demos show Azure App Service and Azure Container Instances (ACI). App Service is public on Standard S1 so that you can show scale, deployment slots, and gradual application upgrades. ACI is private: it uses a private IP address inside `vnet-demo09`, and its checks run from a jump VM in that network. Delete the jump VM after the class.

| Demo | Slides | What you will demonstrate | Estimated time | Cost |
|---|---|---|---|---|
| 1. Create the App Service plan | 6-7, 10, 14-15 | Create a Standard S1 Linux plan, review tiers, and show scale up, scale out, and autoscale on the plan. | 20 minutes | Standard S1 (paid) |
| 2. Create and manage the web app | 15-22 | Create the app, deploy version 1, add a staging slot, rotate to version 2, secure the app, add a custom domain, and back up and restore. | 45 minutes | Standard S1 (paid) |
| 3. Azure Container Instances | 25, 27-29 | Create and configure a container group on a private IP and verify it from the jump VM. | 15 minutes | Small paid container |

![Module 9 lab preparation and three demo flows](./Module-09-Lab-Overview.svg)

Slide 34 lists the separate Lab 09a, 09b, and 09c exercises, and the speaker notes link to each one. Use them for hands-on practice after the demos.

## Prepare the lab

1. In the Azure portal, verify the intended tenant and subscription. Use the lab subscription.
2. Confirm that you have Contributor access. Sign in with MFA when prompted.
3. Install Azure PowerShell modules `Az.Accounts`, `Az.Resources`, `Az.Network`, and `Az.Compute`, the Bicep CLI, and the Azure CLI (`az`). The Azure CLI deploys the demo app with your Entra sign-in, so no publish profile is needed.
4. Check quota in **West US 3** for App Service Standard (S1 and S2), container instances (1 vCPU and 1 GiB), and one `Standard_D2s_v5` VM.
5. The jump VM's NSG has no inbound rules. Participants troubleshoot access to the jump VM as part of the exercise.
6. The script generates a web app name such as `az104-d09-web-xkq` and checks that it is available. It prints the name. Use that name wherever this guide shows `<your unique name>`. To choose your own, pass `-WebAppName`.
7. For the custom domain, buy the domain and host it in Azure DNS before class if you can. If the domain is not ready, use the portal fallback in Demo 2.
8. Do not enter publish profiles, account keys, connection strings, or registry credentials. The demo app has no secrets, and the container images are public Microsoft samples.
9. Defender for Cloud is enabled on this subscription. Expect it to report recommendations for the lab. Do not change Defender settings during the class.

### Run the preparation script

Sign in and select the intended subscription, then run the script from the folder that contains `Deploy-Module09Lab.ps1` and `m09-lab-preparation.bicep`:

Sign in if needed, select the subscription, and run the script:

```powershell
if (-not (Get-AzContext)) { Connect-AzAccount }
.\Deploy-Module09Lab.ps1
```

The script does not open RDP. The jump VM's NSG has no inbound rules.

The script:

- Registers `Microsoft.Web`, `Microsoft.ContainerInstance`, `Microsoft.OperationalInsights`, `Microsoft.Network`, and `Microsoft.Compute` if they are not already registered.
- Creates `rg-az104-m09-demo` in West US 3, tagged `Purpose=ClassroomDemo`.
- Checks that the web app name is available.
- Asks for the jump VM administrator password privately and deploys the network, the jump VM, and the backup storage account from `m09-lab-preparation.bicep`.
- Prints the backup storage account name. You need it in Demo 2.

The deployment creates `vnet-demo09` (`10.69.0.0/16`) with these subnets:

| Subnet | Address range | Purpose |
|---|---|---|
| `snet-vm` | `10.69.1.0/24` | Jump VM, with `nsg-demo09` |
| `snet-aci` | `10.69.3.0/24` | Container instances, delegated to ACI |

It also creates the jump VM `vm-demo09` with public IP `pip-demo09`. Its NSG `nsg-demo09` has no inbound rules. The backup storage account has public blob access turned off and the container `app-backups`.

**Exception to the private-only rule:** App Service backups write to the storage account over its public endpoint, because App Service does not reach it through a private endpoint in this lab. Confirm that your policies allow this before class. If they do not, do Demo 2's backup section as a walkthrough only.

The script does not create the App Service plan, web app, or container instance. Those are created during the demos.

### Prepare the demo app

The demo app is in the `demo-app` folder. It shows its version, the `DEMO_RELEASE` and `DEMO_ENV` settings, the instance that answered, and the time. Create a zip file of its contents, with the files at the top level of the archive:

```powershell
Compress-Archive -Path .\demo-app\* -DestinationPath .\demo-app-v1.zip -Force
```

For the rotation in Demo 2, change `"version"` in `demo-app\package.json` from `1.0.0` to `1.1.0`, then create `demo-app-v2.zip` the same way. Change the version back to `1.0.0` after class.

## Demo 1: Create the App Service plan

**Slides:** 6-7, 10, 14-15

**Goal:** Show that the App Service plan provides the compute, region, and tier for apps, and how it scales.

![Demo 1 App Service plan](./Module-09-Demo-1-App-Service-Plan.svg)

**Resources:** Resource group `rg-az104-m09-demo`, plan `asp-demo09` (Standard S1, Linux).

### Create the plan

1. Open **App Service plans > Create**. Configure:

   | Setting | Value |
   |---|---|
   | Subscription | Your lab subscription |
   | Resource group | `rg-az104-m09-demo` |
   | Name | `asp-demo09` |
   | Operating System | **Linux** |
   | Region | **West US 3** |
   | Pricing plan | **Standard S1**. Select **Explore pricing plans**, open the **Standard** tab, and choose **S1**. The wizard defaults to Premium V3 P1V3, which costs more, so change it. |

2. Select **Review + create**, then **Create**. Wait for the deployment to succeed.
3. Open the plan's Overview and show its region, OS, and tier.

### Review the tiers

1. Open `asp-demo09 > Settings > Scale up (App Service plan)`. Show the tier groups: **Dev/Test**, **Production**, and **Legacy**. In the Legacy group, Standard S1 sits with Standard S2 and S3 and the Premium v2 tiers. Point out the Premium V3 tiers in Production, and note their higher prices.
2. Explain that Free and Basic have no deployment slots, and Standard adds slots, autoscale, and more instances. Do not change the tier in this step.
3. Explain that the plan defines compute. Several apps can share one plan and its capacity.

### Scale up and scale out

1. Open **Scale up**, select **Premium** or **S2** if budget allows, select **Apply**, and wait for the change to finish. Confirm the tier on the Overview. Then scale back to **Standard S1**. Scale up changes the size of each instance, not the number of instances.
2. Open **Scale out**, select **Manual**, and set the instance count to `2`. Select **Save**, wait for two instances, then set it back to `1`. Scale out adds instances.
3. Select **Custom autoscale**. If the portal asks for an autoscale setting name, keep the suggested name. Keep the resource group `rg-az104-m09-demo`.
4. Under **Default**, set **Scale mode** to **Scale based on a metric**.
5. Select **Add a rule**. In the scale rule pane, keep the defaults: **CPU Percentage** greater than `70`, with an average duration of `10 minutes`; set **Operation** to **Increase count by** `1` and keep the cooldown at `5 minutes`. Select **Add**.
6. Select **Add a rule** again. Set **Operator** to **Less than**, set the **Metric threshold to trigger scale action** to `30`, set **Operation** to **Decrease count by** `1`, and keep the cooldown at `5 minutes`. Select **Add**.
7. Under **Instance limits**, set **Minimum** to `1`, **Maximum** to `2`, and **Default** to `1`. Select **Save**.
8. Explain that autoscale reacts to load. It does not trigger during class unless you generate traffic.

**Explain:** The plan sets the price, region, and features. Scale up changes instance size. Scale out adds or removes instances. Autoscale automates scale out with rules you define.

**Verify:** The plan is Standard S1 and Linux. The tier returns to S1 after scale up, and the instance count returns to 1 after the manual test.

**Troubleshooting:** If the scale up options are missing, check that the plan is Linux or Windows with a supported tier and that your region supports it. If the count does not rise, check the activity log and quota.

**Cleanup:** Return the plan to S1 with one instance. Open **Scale out**, select **Manual**, set the instance count to `1`, select **Save**, and keep the plan for Demo 2.

## Demo 2: Create and manage the web app

**Slides:** 15-22

**Goal:** Create the app, deploy it, use slots to rotate to a new version, secure it, add a custom domain, and back it up and restore it.

![Demo 2 web app, slots, custom domain, and backup](./Module-09-Demo-2-Web-App.svg)

**Resources:** Web app `<your unique name>` in `asp-demo09`, slot `staging`, custom domain `<your domain or subdomain>`, and the backup storage account from the script output.

### Create the web app

1. Open **App Services > Create > Web App**. Configure:

   | Setting | Value |
   |---|---|
   | Resource group | `rg-az104-m09-demo` |
   | Name | The unique name you checked in preparation |
   | Publish | **Code** |
   | Runtime stack | **Node 22 LTS** |
   | Operating System | **Linux** |
   | Region | **West US 3** |
   | App Service Plan | `asp-demo09` |

2. On **Networking**, keep public access on.
3. On **Monitoring**, turn off Application Insights if it appears.
4. Do not configure continuous deployment, GitHub, or publishing credentials.
5. Select **Review + create**, then **Create**. Wait for the deployment to succeed.

### Deploy version 1 and set the environment

1. Sign in with the Azure CLI and deploy the zip file:

   ```powershell
   az login
   az webapp deploy --resource-group rg-az104-m09-demo --name '<your unique name>' --src-path .\demo-app-v1.zip --type zip
   ```

2. Open the web app's **Overview** and select the **Default domain** link. The page shows **App version 1.0.0**.
3. Open **Settings > Environment variables** and add `DEMO_RELEASE` = `release-a` and `DEMO_ENV` = `production`. Save and let the app restart.

### Add a staging slot and rotate to version 2

1. Open the App Service plan's **Scale out** blade and set the instance count to `2`. Confirm that both production instances are running before the upgrade.
2. Open **Deployment slots > Add slot**. Name it `staging`, select **Clone settings from production**, and select **Add**.
3. In `staging`, open **Environment variables** and set `DEMO_RELEASE` = `release-b` and `DEMO_ENV` = `staging`. Mark `DEMO_ENV` as a **deployment slot setting**. Save.
4. Deploy version 2 to the slot:

   ```powershell
   az webapp deploy --resource-group rg-az104-m09-demo --name '<your unique name>' --slot staging --src-path .\demo-app-v2.zip --type zip
   ```

5. Open the `staging` hostname. It shows **App version 1.1.0**, while production still shows 1.0.0.
6. Keep a browser tab on the production URL. Open **Deployment slots > Swap**, set **Source** to `staging` and **Target** to production, review the settings, and select **Swap**.
7. Refresh production. It shows version 1.1.0 and `release-b`, while `DEMO_ENV` stays with the slot.
8. Explain that App Service warms both production instances and the staged application before it routes traffic, so users do not see downtime or a cold start.
9. Roll back by swapping again. Production returns to version 1.0.0 and `release-a`.

### Secure the app

1. Open **Settings > Configuration > General settings**. Turn on **HTTPS Only** and set the minimum inbound TLS version to 1.2.
2. Open **Settings > Networking > Access restrictions** and show the rules. Adding any allow rule blocks every other address, including the class, so do not add one during the demo. If you want to show how a rule works, add it only to a test slot, and remove it immediately.
3. Open **Settings > Authentication** and show the identity-provider options. Do not turn on authentication for the demo app.
4. Open **Settings > Certificates** and show how to bind a managed certificate to the custom domain.
5. Open **Diagnose and solve problems** and **Diagnostic settings** to show where logs and diagnostics are configured.
6. Explain that secrets belong in Azure Key Vault, which the demo does not create.

### Add a custom domain

Live steps, for a domain you bought and hosted in Azure DNS:

1. Open the DNS zone for your domain in Azure DNS and add a **CNAME** record named `www` that points to the web app's default hostname (`<your unique name>.azurewebsites.net`).
2. In the web app, open **Settings > Custom domains**, copy the **Custom domain verification ID**, and add a **TXT** record named `asuid.www` with that value in the same zone.
3. Select **Add custom domain**, enter `www.<your domain>`, and validate it.
4. Add a managed certificate for the custom domain and bind it with the **SNI SSL** option.
5. Browse to `https://www.<your domain>` and confirm the same page loads.

Portal fallback, if the domain is not ready: show the **Custom domains** blade and the record types in the Azure DNS zone. Explain that the custom domain must be verified before it can be added. Do not add a record for a domain you do not own.

Explain that name server changes at the registrar can take time to propagate. Allow time before class.

### Back up and restore

1. Open **Settings > Backups > Configure**. Select the backup storage account from the script output and the container `app-backups`. Choose a backup name and keep scheduled backups off for the demo.
2. Select **Backup**. Wait for the backup to finish, and show its status and time.
3. Explain what is included: app configuration, file content, and any connected database, if configured. Partial backups can exclude items. Backups need a Standard tier or higher.
4. To restore, open **Backups**, select the backup, and choose **Restore**. Show the choice of restoring over this app or creating a new app. For the demo, restore to a new app named `<your unique name>-restore` and delete it afterward.

**Explain:** Slots reduce risk during upgrades. Security settings protect the app's access and transport. Custom domains give users a memorable address. Backups protect configuration and content and allow restore.

**Verify:** Production has two instances, the staging slot is `1.1.0`, production returns to `1.0.0` after rollback, HTTPS Only is on, the custom domain loads over HTTPS if configured, and the backup appears in the list.

**Troubleshooting:** If **Add slot** is missing, the plan is below Standard. If the custom domain fails validation, check the CNAME and TXT records in the DNS zone and wait for propagation. If the backup fails, check the storage account's firewall and the container name.

**Cleanup:** Delete the restored app if you created one. Delete `staging`. Remove the custom domain binding and, if the domain is for this demo only, its DNS records. Set the App Service plan back to one instance. Keep the web app for the rest of the class.

## Demo 3: Azure Container Instances

**Slides:** 25, 27-29

**Goal:** Create and configure a container group on a private IP inside the VNet, and verify it from the jump VM.

![Demo 3 Azure Container Instances container group on a private IP](./Module-09-Demo-3-ACI.svg)

**Resources:** Container group `aci-demo09`, image `mcr.microsoft.com/azuredocs/aci-helloworld:latest`, subnet `snet-aci`.

### Create the container instance

1. Open **Container instances > Create**. Configure:

   | Setting | Value |
   |---|---|
   | Resource group | `rg-az104-m09-demo` |
   | Container name | `aci-demo09` |
   | Region | **West US 3** |
   | Image source | **Other registry** |
   | Image | `mcr.microsoft.com/azuredocs/aci-helloworld:latest` |
   | Size | 1 vCPU and 1 GiB memory |
   | Restart policy | **Always** |

2. On **Networking**, select **Deploy to a virtual network**. Select `vnet-demo09` and `snet-aci`. Set the IP type to **Private**, add TCP port `80`, and leave the DNS name label empty.
3. Do not add environment variables, secrets, or volumes.
4. Select **Review + create**, then **Create**. Wait for the deployment to succeed.

### Verify from the jump VM

1. Open the container instance's **Overview**. Confirm that **State** is **Running** and note the **Private IP address**.
2. In the jump VM, browse to `http://<private IP>:80`. The sample page should load over HTTP. The sample has no TLS, so do not send sensitive information to it.
3. In the portal, open **Containers > Logs**, refresh after you load the page, and show the sample's output.
4. Open **Containers > Properties** and point out the CPU, memory, and image. Explain that containers in a group share a lifecycle, a network, and volumes. This demo has one container.

**Explain:** ACI runs containers without a VM to manage. A private IP means only the VNet can reach it. The container's filesystem is not durable storage.

**Verify:** The state is **Running**, the private IP responds on port 80 from the jump VM, and the logs show output.

**Troubleshooting:** `ImagePullFailed` usually means the image name is wrong, the subnet cannot reach the image registry, or the service is at capacity. If the page does not load, confirm that the container is on `snet-aci` with port 80 open, and that you are browsing from the jump VM, not your computer.

**Cleanup:** Delete the container group after the demo.

## Cleanup

1. After the last demo, delete the module resource group:

   ```powershell
   .\Deploy-Module09Lab.ps1 -RemoveDemoGroup
   ```

   The script asks for confirmation. Use `-WhatIf` to preview the deletion.
2. Confirm in the portal that `rg-az104-m09-demo` is gone. Deleting the group removes the VNet, the jump VM, the App Service plan and app, the backup storage account, and the ACI group.
3. If the custom domain is for this demo only, remove its DNS records from the Azure DNS zone and delete the zone.
4. Log Analytics workspaces keep deleted data for a retention period. Do not purge them.

## Microsoft references

- [App Service plans](https://learn.microsoft.com/azure/app-service/overview-hosting-plans)
- [Scale up an app](https://learn.microsoft.com/azure/app-service/manage-scale-up)
- [Automatic scaling in App Service](https://learn.microsoft.com/azure/app-service/manage-automatic-scaling)
- [Deployment slots](https://learn.microsoft.com/azure/app-service/deploy-staging-slots)
- [Deploy to App Service with the Azure CLI](https://learn.microsoft.com/azure/app-service/deploy-zip)
- [Secure an App Service app](https://learn.microsoft.com/azure/app-service/overview-security)
- [Map a custom domain to App Service](https://learn.microsoft.com/azure/app-service/app-service-web-tutorial-custom-domain)
- [Back up and restore an App Service app](https://learn.microsoft.com/azure/app-service/manage-backup)
- [Azure Container Instances in a virtual network](https://learn.microsoft.com/azure/container-instances/container-instances-virtual-network-concepts)
