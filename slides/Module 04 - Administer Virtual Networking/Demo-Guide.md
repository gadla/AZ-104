# Module 04 Demo Guide: Administer Virtual Networking

Presentation: [AZ-104T00A-ENU-PowerPoint_04.pptx](./AZ-104T00A-ENU-PowerPoint_04.pptx).

This English-language guide is for instructors to demonstrate the activities and for participants to repeat them in a dedicated non-production tenant and subscription they control. The demos follow the deck's Virtual Networks, Network Security Groups, and Azure DNS demonstration sequence.

## Before you begin

- Confirm the active tenant and subscription in **Azure portal > Settings > Directories + subscriptions**. Use only a tenant and subscription you are authorized to administer.
- Use a dedicated, non-production subscription. Do not connect this demo VNet to production, on-premises networks, or other VNets.
- The portal demos use `rg-az104-m04-demo`. The Bicep deployment for Demo 2 creates the separate resource group `rg-az104-m04-nsg-asg-demo`. If either group or a named resource already exists, stop and inspect it. Do not deploy into or delete resources you did not create.
- The lab architecture on slide 32 uses `az104-rg4`. This guide uses a separate resource group so its demo resources remain isolated and can be safely cleaned up.
- The example VNet address space is `10.20.0.0/16`, with `10.20.10.0/24` and `10.20.20.0/24` subnets. Check for overlap with your organization and any networks you may connect to before creating them. If these ranges overlap, stop and obtain an approved replacement range before continuing.
- Demo 2 deploys two VMs and two Standard Public IP addresses. These resources and their disks incur charges while they exist. The VMs have no SSH or RDP inbound rule. Delete the Bicep resource group after the DNS demo.
- You need permission to create a subscription-scoped deployment and resource group, deploy network and VM resources, use **Run command** on the demo VMs, and create DNS resources and VNet links. Do not grant yourself additional access.
- Do not change external DNS records, domain registrar settings, Entra custom domains, or organization DNS settings. Delete only the resources created for this demo.

## Demo 1: Virtual networks, subnets, and public IP addresses

**Slides:** 10

**Goal:** Create a VNet and two non-overlapping subnets, then review how a Public IP address differs from a private IP address.

**Resources:** `rg-az104-m04-demo`, `vnet-m04-demo`, `snet-shared`, `snet-db`, and optionally `pip-m04-demo`.

1. In **Resource groups > Create**, create `rg-az104-m04-demo` in **West Europe**. If the fixed name already exists, stop and inspect it instead of choosing a suffix or deleting it.
2. In **Virtual networks > Create**, select the lab subscription and resource group, set the name to `vnet-m04-demo`, and select **West Europe**.
3. In **IP addresses**, set the address space to `10.20.0.0/16`. Remove or edit any default subnet that overlaps the plan, then create:
   - `snet-shared`: starting address `10.20.10.0`, size `/24`
   - `snet-db`: starting address `10.20.20.0`, size `/24`
4. Do not add a route table, service endpoint, delegation, NAT Gateway, Azure Firewall, or Bastion for this demo. Leave DNS servers at **Default (Azure-provided)**.
5. Select **Review + create > Create**. Open the VNet and verify the address space and both subnet ranges. A `/24` contains 256 addresses; Azure reserves five, leaving 251 assignable addresses.
6. Optional, if the cost is approved: create a Public IP address named `pip-m04-demo` in the same resource group and region. Select **IPv4**, **Standard**, and **Static**. Leave it unassociated. If the portal requires an availability-zone choice and **No zone** is available, select it. Otherwise use a supported default or skip this optional step.
7. Open the Public IP resource, if created, and confirm an address is assigned and **Associated to** is empty. Do not attach it to a NIC or configure a DNS name label.

**Verify:** The VNet contains the two planned, non-overlapping subnets. The optional Public IP is a separate resource, not an address assigned directly to the VNet.

**Cleanup:** Delete `pip-m04-demo` after this demo if you created it. Keep the resource group and VNet for the next demos.

## Demo 2: Network Security Groups and Application Security Groups

**Slides:** 20

**Goal:** Start with HTTP blocked, allow it to one VM by private IP, then replace that rule with an ASG rule that allows it to both VMs.

**Resources:** The Bicep deployment creates `rg-az104-m04-nsg-asg-demo`, `vnet-m04-nsg-asg-demo`, `snet-web`, `nsg-m04-web`, two Ubuntu VMs, and one Public IP for each VM. It deliberately does not create an ASG or custom NSG rules so those can be demonstrated in the portal.

![Module 04 Demo 2: NSG and ASG traffic flow](./demo2-nsg-asg.svg)

1. From the Module 04 directory, run the single deployment command in **PowerShell 7.3 or later** (`pwsh`). The script does not run in Windows PowerShell 5.1:

   ```powershell
   .\Deploy-NSG-ASG-Demo.ps1
   ```

   The script uses the active Azure CLI subscription context, signs in if no context is available, creates a temporary Ed25519 key pair without prompting, previews the deployment, and proceeds automatically if the preview succeeds. It stops if the resource group already exists or a deployment check fails. The temporary key pair is deleted when the script exits; no passphrase or private key is saved in the repository. If you have multiple subscriptions, set the intended one as the active Azure CLI context before running the script. If `Standard_B1s` is unavailable or your subscription lacks quota, the script's VM size can be changed to another small approved size in `main.bicep`.

2. Open `nsg-m04-web` and inspect **Inbound security rules**. The NSG has no custom allow rules. Review the default `DenyAllInBound` rule.
3. Open **Outbound security rules** and review the defaults. Do not add outbound rules for this demo.
4. Open both VM pages and note their public IPs. Browse to `http://<web1-public-ip>` and `http://<web2-public-ip>`. Both requests should be blocked. Do not add SSH or RDP access.
5. In `nsg-m04-web` **Inbound security rules > Add**, create an Allow rule for only the first VM:
   - Source: **My IP address**. The portal fills in the public IP address that you use to access it. Confirm that it is an IPv4 address; a single address is equivalent to `/32`.
   - Source port: `*`
   - Destination: **IP Addresses**, `10.20.10.4`
   - Service: **HTTP**
   - Action: **Allow**
   - Priority: `200`
   - Name: `Allow-HTTP-Web1`

   If the pages in the next step do not load, your browser might use a different outbound address than the portal, for example through a proxy or VPN. Run `curl.exe -4 https://ifconfig.me` on your computer, then set the rule source to **IP Addresses** with that address and `/32`.
6. Browse to both Public IP addresses again. `vm-m04-web1` should display its Hello World page and `vm-m04-web2` should remain blocked. Inbound NSG rules are evaluated after Azure translates the destination Public IP to the VM's private IP, so the first rule uses `10.20.10.4`, not the Public IP.
7. In **Application security groups > Create**, create `asg-m04-web` in `rg-az104-m04-nsg-asg-demo`, in the same subscription and **West Europe** region as the VMs.
8. Open `asg-m04-web` and, on its **Overview** page, select **Add** in the network interfaces section.
9. Add `nic-m04-web1` and `nic-m04-web2`, then verify that both appear in the ASG's network interfaces list with private IP addresses `10.20.10.4` and `10.20.10.5`. Both NICs must be in `vnet-m04-nsg-asg-demo`.
10. Delete `Allow-HTTP-Web1`. Add a replacement Allow rule:
    - Source: the same source that worked for `Allow-HTTP-Web1` (**My IP address**, or your `/32` under **IP Addresses**)
    - Source port: `*`
    - Destination: **Application security group**, `asg-m04-web`
    - Service: **HTTP**
    - Action: **Allow**
    - Priority: `200`
    - Name: `Allow-HTTP-Web-ASG`
11. Browse to both Public IP addresses. Both Hello World pages should load, and each page identifies its VM. Review the effective security rules for both NICs to see the subnet NSG rule applied to each ASG member.

The rule wizard also offers service tags such as **Internet**. Explain that a service tag represents a maintained set of IP prefixes, but keep the rule source restricted to your own IPv4 `/32` or the approved classroom egress range.

**Verify:** Initially both endpoints are blocked. The private-IP rule allows only `vm-m04-web1`. After replacing it with the ASG rule, both endpoints are allowed. The ASG groups the two NICs; the NSG rule controls their traffic.

**Safety and cleanup:** The rule source must be your current public IPv4 address or a narrow, approved classroom egress range. Do not use `Any` or `Internet` as the source, and never allow inbound SSH or RDP. Public IP addresses make the endpoints Internet-routable, so keep the HTTP rule narrow and delete `rg-az104-m04-nsg-asg-demo` after the DNS demo. The Bicep deployment uses two files: `main.bicep` creates the resource group and deploys `resources.bicep` into it.

## Demo 3: Public and private Azure DNS zones

**Slides:** 28

**Goal:** Create and test public DNS records, then demonstrate automatic VM registration in a private DNS zone.

**Resources:** Public zone `m04-demo.example.com`, private zone `m04-demo.internal`, VNet link `link-m04-demo`.

1. In **DNS zones > Create**, create the Public DNS zone `m04-demo.example.com` in the demo resource group. `example.com` is reserved for documentation examples. Do not delegate it or change external DNS.
2. In the public zone, add an A record set:
   - Name: `www`
   - TTL: `60` seconds
   - IP address: `192.0.2.10`

   `192.0.2.10` is a documentation-only address, not a real website.
3. Add a CNAME record set:
   - Name: `alias`
   - TTL: `60` seconds
   - Alias: `www.m04-demo.example.com`

   If the portal requires a trailing dot, enter `www.m04-demo.example.com.`
4. On the public zone's **Overview** page, review the four assigned name servers and copy one. On your computer, open PowerShell and query it directly:

   ```powershell
   $nameServer = Read-Host "Paste one name server shown on the public zone Overview page"
   nslookup -type=A www.m04-demo.example.com $nameServer
   nslookup -type=CNAME alias.m04-demo.example.com $nameServer
   ```

   The first query should return `192.0.2.10`; the second should point to `www.m04-demo.example.com`. If the local network blocks direct DNS queries, verify the records in the portal instead.

   **Why does this work without owning the domain?** Azure DNS lets you create a zone and stores its records on the assigned public name servers. The commands ask one of those servers directly, so they can be run from your computer. Other people can create separate zones with the same name and different assigned name servers. This does not give them ownership of the domain. Normal DNS resolvers follow the public DNS hierarchy and are not expected to find this zone because the owner of `example.com` has not delegated it to your Azure name servers. Do not change any registrar or parent-zone settings for this demo.
5. In **Private DNS zones > Create**, create the private zone `m04-demo.internal` in `rg-az104-m04-demo`. Do not add any records manually.
6. In the private zone, open **Virtual network links > Add**. Set the link name to `link-m04-demo`, select the subscription and `vnet-m04-nsg-asg-demo` from `rg-az104-m04-nsg-asg-demo`, and enable **Enable auto registration**. Save and verify that the link status is complete. A VNet can have auto-registration enabled for only one private DNS zone.
7. Return to the private zone's **Overview** or **Recordsets** page and refresh it. Azure automatically creates A records for the VMs' primary network interfaces:
   - `vm-m04-web1`: `10.20.10.4`
   - `vm-m04-web2`: `10.20.10.5`

   If the records are not visible yet, wait and refresh. Confirm that both VMs and the VNet link exist and that auto-registration is enabled.
8. Test name resolution from inside the VNet. Open `vm-m04-web1`, select **Operations > Run command > RunShellScript**, enter the following command, and select **Run**:

   ```bash
   nslookup vm-m04-web2.m04-demo.internal
   ```

   The output should return `10.20.10.5`. The listed server, `127.0.0.53`, is Ubuntu's local resolver, which forwards the query to Azure DNS. **Run command** works through the Azure VM agent, so it needs no SSH access or inbound NSG rule.
9. Run `nslookup vm-m04-web2.m04-demo.internal` on your own computer. It should fail because the private zone resolves only from linked virtual networks.


**Important:** Creating a DNS zone does not register a domain or verify ownership of an Entra custom domain. A real public domain must be owned and delegated at its registrar to use Azure DNS publicly. Do not make those changes for this demo.

## Final cleanup

1. Confirm the active tenant and subscription again.
2. In `rg-az104-m04-demo` and `rg-az104-m04-nsg-asg-demo`, verify that every listed resource was created for this exercise. Do not delete anything you did not create.
3. Delete both resource groups only if each contains only these demo resources and you created them for this exercise. This removes the VNet, NSG, ASG, NICs, VMs, Public IPs, DNS zones, and VNet link.
4. Confirm both resource groups and their resources are deleted. Do not rely on stopping or deallocating a resource to avoid all charges.

## Microsoft references

- [Virtual network concepts and best practices](https://learn.microsoft.com/azure/virtual-network/concepts-and-best-practices)
- [Public IP addresses](https://learn.microsoft.com/azure/virtual-network/ip-services/public-ip-addresses)
- [Manage network security groups](https://learn.microsoft.com/azure/virtual-network/manage-network-security-group)
- [Application security groups](https://learn.microsoft.com/azure/virtual-network/application-security-groups)
- [Public DNS zones and records](https://learn.microsoft.com/azure/dns/dns-zones-records)
- [Private DNS zones and VNet links](https://learn.microsoft.com/azure/dns/private-dns-getstarted-portal)
- [Private DNS auto-registration](https://learn.microsoft.com/azure/dns/private-dns-autoregistration)
