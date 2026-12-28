# Module 08 Demo Guide: Administer Azure Virtual Machines

Presentation: [AZ-104T00A-ENU-PowerPoint_08.pptx](./AZ-104T00A-ENU-PowerPoint_08.pptx).

The demos use one Windows VM to show creation, connection, and resizing. The availability walkthrough is portal-only. The Windows scale set is a separate, optional deployment.

| Demo | Slides | What you will demonstrate |
|---|---|---|
| 1. Create and connect | 7-12, 29 | Create a Windows VM and connect using RDP. |
| 2. Resize the VM | 8-10 | Resize the VM and confirm the new processor and memory values. |
| 3. Availability options | 16-19 | Compare availability zones and availability sets in the creation wizard. |
| 4. Virtual Machine Scale Sets | 20-22 | Scale instances manually and review autoscale settings. |

![Module 8 lab preparation and four demo flows](./Module-08-Lab-Overview.svg)

Slides 25-27 introduce the separate [Manage Virtual Machines lab](https://microsoftlearning.github.io/AZ-104-MicrosoftAzureAdministrator/Instructions/Labs/LAB_08-Manage_Virtual_Machines.html). Slides 26-27 label it Lab 09, but the linked lab is Lab 08.

## Prepare the lab

1. In the Azure portal, verify the intended tenant and subscription. Use a non-production subscription in **West Europe**.
2. Confirm you can create and manage the lab resources. Check regional and VM-family vCPU quotas under **Subscriptions > Usage + quotas**. The suggested VM uses 4 vCPUs initially and 8 after resizing; the optional scale set uses up to 8 more for two instances. Allow up to 16 vCPUs if the resized VM and both scale-set instances run together. Adjust the quota check for different sizes. Quota does not guarantee capacity.
3. Install Azure PowerShell modules `Az.Accounts` and `Az.Resources` and the Bicep CLI.
4. Confirm your computer has a Remote Desktop client and can make outbound RDP connections. The demo uses a Standard public IP and allows RDP only from your approved public IP address. If your policy prohibits this connection, use an approved private connection or show the creation wizard without deploying.
5. Choose a unique Windows local administrator password. Enter it privately when prompted; do not put it in a command, guide, or shared screen.

The VM, disks, public IP, and optional scale-set instances incur charges. Stop or delete the resources when finished.

### Deploy the lab

Select the intended Azure tenant and subscription, then run the script from the folder containing `Deploy-Module08Lab.ps1` and `m08-lab-preparation.bicep`:

```powershell
.\Deploy-Module08Lab.ps1
```

The script creates `rg-az104-m08-demo`, `vnet-demo08` (`10.68.0.0/16`), `snet-vm` (`10.68.1.0/24`), `nsg-demo08` associated with the subnet, and the Standard static public IP `pip-demo08`. The NSG has Azure's default rules but no custom rules. The script stops if these lab resources already exist; it does not create a VM.

## Demo 1: Create and connect to a Windows VM

**Slide:** 12

**Goal:** Connect the VM's image, size, and network choices to a working RDP session.

![Demo 1 Windows VM, subnet NSG, and RDP connection](./Module-08-Demo-1-Topology.svg)

### Prepare the network

1. Open `nsg-demo08 > Inbound security rules > Add` and configure:

   | Setting | Value |
   |---|---|
   | Source | **IP Addresses**: your approved public egress IP with `/32` |
   | Source port ranges | `*` |
   | Destination | **Any** |
   | Service / protocol | **RDP** / TCP |
   | Destination port | `3389` |
   | Action / priority | **Allow** / `100` |
   | Name | `Allow-RDP-Instructor` |

2. Confirm that `pip-demo08` exists in `rg-az104-m08-demo` as a Standard, IPv4, Static public IP. The script created it; do not create another one.

### Create the VM

1. Open **Virtual machines > Create > Azure virtual machine**. On **Basics**, configure:

   | Setting | Value |
   |---|---|
   | Resource group | `rg-az104-m08-demo` |
   | Virtual machine name | `vm-demo08` |
   | Region | **West Europe** |
   | Availability options | **No infrastructure redundancy required** |
   | Image | **Windows Server 2025 Datacenter: Azure Edition**, x64 Gen 2 |
   | Size | `Standard_D4ads_v6` (4 vCPUs, 16 GiB RAM), if available |
   | Username | `azureadmin` |
   | Public inbound ports | **None** |

   Enter the administrator password privately. If the image or size is unavailable or not permitted, choose an approved equivalent and note its vCPU and memory values.

2. On **Disks**, keep the default **Standard SSD LRS** OS disk.
3. On **Networking**, set **Virtual network** to `vnet-demo08` (select **Use existing**), **Subnet** to `snet-vm`, and **Public IP** to `pip-demo08` (select **Use existing**). Set **NIC network security group** to **None** because the subnet already has `nsg-demo08`. Do not enable another public inbound rule.
4. On **Management**, use managed boot diagnostics if available. Leave optional paid services and automatic shutdown disabled unless required for your environment.
5. Select **Review + create**, check the configuration and estimated cost, then select **Create**. Wait for the deployment to succeed.

### Connect with RDP

1. Open `vm-demo08 > Overview`. Note its public and private IP addresses and confirm the VM is **Running**.
2. Review **Networking > Network settings** or the NIC's **Effective security rules**. Confirm that RDP is allowed from your approved IP.
3. On your computer, open PowerShell and enter the public IP shown in the VM overview:

   ```powershell
   $vmIp = Read-Host 'VM public IP'
   Test-NetConnection -ComputerName $vmIp -Port 3389
   ```

4. In the VM's **Connect > Native RDP** page, download and open the RDP file. Sign in as `vm-demo08\azureadmin` using the local administrator password. This demo uses a local account, not Microsoft Entra VM sign-in.
5. In the VM, open PowerShell and run:

   ```powershell
   hostname
   Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version
   ```

   Confirm the hostname is `vm-demo08` and the OS is Windows Server 2025.

**Explain:** Azure manages the physical infrastructure; the customer manages the guest OS. A public IP provides an address, while NSG rules control permitted traffic. A VM showing **Running** does not by itself prove RDP or the application is working.

**Troubleshooting:** For a timeout, check the actual public egress IP, the subnet NSG, any NIC NSG, and outbound TCP `3389` from your computer. An authentication failure calls for checking the local username and password. Do not open RDP to all sources to troubleshoot.

## Demo 2: Resize the VM

**Slides:** 8-10

**Goal:** Demonstrate vertical scaling by changing the VM's size and confirming the new resources inside Windows.

1. Connect to `vm-demo08` over RDP. Open PowerShell and record the current processor and memory values:

   ```powershell
   Get-CimInstance Win32_ComputerSystem |
       Select-Object Name, NumberOfLogicalProcessors, @{Name='MemoryGiB'; Expression={[math]::Round($_.TotalPhysicalMemory / 1GB, 1)}}
   ```

2. Close the RDP session. In the Azure portal, open `vm-demo08 > Overview`, select **Stop**, and wait for **Stopped (deallocated)**.
3. Open `vm-demo08 > Availability + scale > Size`. Set the **vCPUs** filter to `8` and the **RAM (GiB)** filter to `32`. Select `Standard_D8s_v6` if available, review the cost per month, and select **Resize**. This example changes from 4 vCPUs and 16 GiB RAM to 8 vCPUs and 32 GiB RAM. Review quota first. If the target is unavailable, choose another 8 vCPU, 32 GiB size from the list or show the list without resizing.
4. Select **Start** and wait for **Running**. Reconnect using the static public IP and repeat the `Get-CimInstance` command from step 1. If the resize succeeded, compare the processor and memory values with the earlier result. The hostname remains the same.

**Explain:** Resizing changes the resources of one VM. A resize can require deallocation and downtime. The OS disk, hostname, and public IP remain the same.

**Troubleshooting:** A missing resize option can be caused by region, capacity, quota, or size compatibility. If the new values do not appear in Windows, confirm that the VM restarted and wait a few minutes before reconnecting.

**Optional:** In `rg-az104-m08-demo`, select the VM in the resource list and review **Move > Move to another resource group**. Cancel without moving it. Moving resources between resource groups does not move them to another region.

## Demo 3: Compare availability options

**Slides:** 16-19

**Goal:** Compare availability zones with availability sets without deploying more VMs.

1. Open `vm-demo08 > Overview` or **Properties** and show that the demo VM was created without an availability zone or set.
2. Open **Virtual machines > Create > Azure virtual machine**. In the creation wizard, choose **West Europe** and review **Availability zone** under **Availability options**. Show the available zones and the effect on image and size choices. Do not create the VM.
3. Explain that a single zonal VM does not automatically create another VM or a load balancer. A resilient application needs an appropriate multi-instance design and traffic distribution.
4. Change the availability option to **Availability set**. Open **Create new** and review the fault-domain and update-domain settings. Use `as-demo08` as a draft name. Cancel without creating the set or VM.
5. Explain that fault domains group infrastructure that can share a hardware failure, while update domains support staged platform maintenance. An availability set and availability zones address different failure scopes.

**Expected:** No new VM or availability set is deployed. The wizard does not demonstrate failover or prove an SLA. SLA terms depend on the complete deployment and service configuration.

**Optional:** Slide 23 introduces Azure Arc for managing supported non-Azure resources. Discuss it without registering the instructor's computer.

## Demo 4: Virtual Machine Scale Sets

**Slides:** 20-22

**Goal:** Scale a VM scale set manually and review, without enabling, CPU-based autoscaling.

This deployment is optional. It can use up to two 4-vCPU, 16-GiB instances in addition to the standalone VM. If quota, capacity, or cost is a concern, use the creation wizard for discussion without deploying.

### Create the scale set

1. Open **Virtual machine scale sets > Create** and configure:

   | Setting | Value |
   |---|---|
   | Resource group | `rg-az104-m08-demo` |
   | Scale set name | `vmss-demo08` |
   | Region | **West Europe** |
   | Orchestration mode | **Uniform** (the wizard defaults to Flexible, so change it) |
   | Scaling mode | **Manually update the capacity** |
   | Image | **Windows Server 2025 Datacenter**, x64 Gen 2 (not Azure Edition, which does not support Uniform) |
   | Size | `Standard_D4ads_v6` (4 vCPUs, 16 GiB RAM), if available |
   | Instance count | `1` |
   | Authentication | **Password**, username `azureadmin` |

   Enter the password privately. Select a non-zonal deployment if available; otherwise review the region's available options.

2. Select **Standard SSD LRS** for the OS disk. Open the **Networking** tab and set:

   | Setting | Value |
   |---|---|
   | Virtual network | `vnet-demo08` (select **Use existing**) |
   | Subnet | `snet-vm` |
   | Public IP per instance | **Disabled** |
   | Load balancing | **None** |

   The subnet NSG remains associated with the subnet, but these instances have no public IPs.

3. Keep **Scaling mode** as **Manually update the capacity**. Leave automatic repairs and optional paid monitoring disabled unless required by policy. Review the settings and estimated cost, then select **Create**.
4. After deployment succeeds, open `vmss-demo08 > Instances` and confirm one instance is listed.

### Scale manually

1. Open **Scaling > Manual scale**, set **Instance count** to `2`, and select **Save**.
2. Return to **Instances** and wait until two instances are listed and provisioned.
3. Return to **Scaling**, set the count to `1`, and save. Confirm that one instance is removed.

### Review autoscale

1. Open **Scaling > Custom autoscale**. Review a default condition with **Minimum** `1`, **Default** `1`, and **Maximum** `2`.
2. Add or describe these example rules:

   | Metric | Condition | Action | Cooldown |
   |---|---|---|---|
   | Percentage CPU | Average above `70%` for `10` minutes | Increase count by `1` | `5` minutes |
   | Percentage CPU | Average below `30%` for `10` minutes | Decrease count by `1` | `5` minutes |

3. Review the available **Scale-in policy** choices. Discard the autoscale changes without saving.

**Explain:** The observed `1 > 2 > 1` instance count is manual horizontal scaling. Autoscale is only reviewed; no workload or autoscale event is demonstrated. A scale set can change instance count without a load balancer, but it does not distribute application traffic by itself. Scale-in can remove local instance data.

**Troubleshooting:** If the wizard rejects the image for Uniform orchestration, choose another Windows Server image that it accepts. If the desired count changes but an instance is not provisioned, check the scale set's **Activity log**, regional and family quota, and capacity. The portal's choices differ between Uniform and Flexible orchestration.

## Cleanup

1. Discard any unsaved creation or autoscale changes. Confirm the demo resource group contains only resources created for this demo.
2. Delete `rg-az104-m08-demo` and wait for deletion to complete. This removes the VM, scale set, network, public IP, and managed disks in the group. Inspect for resources that were placed outside the group and remove only those confirmed to belong to the demo.
3. If a VM is only stopped rather than deleted, confirm it is **Stopped (deallocated)**. Deallocation stops compute charges, but disks and public IPs can continue to incur charges.

## Microsoft references

- [Create a Windows VM in the Azure portal](https://learn.microsoft.com/azure/virtual-machines/windows/quick-create-portal)
- [Azure VM sizes](https://learn.microsoft.com/azure/virtual-machines/sizes/overview)
- [Resize a VM](https://learn.microsoft.com/azure/virtual-machines/sizes/resize-vm)
- [Availability sets](https://learn.microsoft.com/azure/virtual-machines/availability-set-overview)
- [Availability zones](https://learn.microsoft.com/azure/reliability/availability-zones-overview)
- [Autoscale a VM scale set in the portal](https://learn.microsoft.com/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-autoscale-portal)
- [Azure Bastion](https://learn.microsoft.com/azure/bastion/bastion-overview)
