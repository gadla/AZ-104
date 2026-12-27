# Module 06 Demo Guide: Administer Network Traffic

Presentation: [AZ-104T00A-ENU-PowerPoint_06.pptx](./AZ-104T00A-ENU-PowerPoint_06.pptx).

This guide follows the presentation's demonstrations. Demos 1 and 2 review configuration in the portal without deploying a Load Balancer or Application Gateway. Demo 3 deploys two VMs and tests Network Watcher. Demo 4 reviews monitoring and flow log settings without enabling them. For a live Load Balancer and Application Gateway exercise, use Lab 06 on slides 32-35.

| Demo | Slides | What participants will see |
|---|---|---|
| 1. Azure Load Balancer | 3, 6-13 | Choose a service and review frontend, backend, probe, and rule settings. |
| 2. Application Gateway | 17-19, 35 | Review a listener and path-based routing. |
| 3. Network Watcher diagnostics | 23-24, 26-30 | Diagnose and repair a deliberately blocked connection. |
| 4. Connection Monitor and VNet flow logs | 24-25 | Compare continuous monitoring and flow logging with a one-time diagnostic test. |

## Before you begin

1. Use a dedicated, non-production subscription. Verify the tenant and subscription in the Azure portal and with `Get-AzContext` in PowerShell. If needed, use `Connect-AzAccount` and `Set-AzContext -SubscriptionId <subscription-id>`.
2. Create a new resource group named `az104-demo06` in **West Europe**, optionally tagged `Purpose=ClassroomDemo`. If it already exists, stop and inspect it; use a different dedicated name rather than deploying into someone else's group. Substitute your chosen name throughout this guide and the linked checklist.
3. Check permissions to create resources in the group and run Network Watcher diagnostics, and sufficient regional VM quota. Demo 3 defaults to two `Standard_B2s` VMs and needs four B-series vCPUs. If unavailable, specify an approved alternative with `-VmSize`.
4. The VMs, disks, and any optional NAT Gateway or public IP addresses incur charges. Do not connect this demo to production networks or open SSH or RDP to the Internet. The VNets use `10.10.0.0/16` and `10.20.0.0/16`; do not connect them to networks with overlapping ranges.
5. Keep passwords private. The deployment script has a default password, so explicitly supply your own secure password as shown below. The script installs missing Azure PowerShell modules and, on Windows, Bicep if needed. It uses an existing resource group if one is supplied, so confirm the group belongs to this demo before running it.

## Demo 1: Choose and review an Azure Load Balancer

**Slides:** 3, 6-13

**Goal:** Compare load-balancing services and show how a frontend, rule, backend pool, and health probe work together.

1. Search for **Load balancing** in the Azure portal and open **Help me choose** if available. Compare a regional HTTP/HTTPS application with non-HTTP TCP traffic. Explain that Application Gateway operates at Layer 7, while Azure Load Balancer distributes TCP or UDP flows at Layer 4.
2. Open **Load balancers > Create**. Select the lab subscription and `az104-demo06`, region **West Europe**, name `lb-demo06`, SKU **Standard**, type **Public**, and tier **Regional**.
3. Under **Frontend IP configuration**, review an IPv4 frontend named `frontend-web` and a new Standard, static public IP named `pip-lb-demo06`. If the portal requires a separate deployment to create the IP, cancel it and review the fields only.
4. Under **Backend pools**, review a pool named `pool-web` and the available backend membership options. Do not add the two Network Watcher VMs to one pool: they are in different VNets.
5. Under **Load balancing rules**, review `rule-http`: frontend `frontend-web`, protocol **TCP**, frontend port `80`, backend port `80`, and backend pool `pool-web`. Review a health probe named `probe-http` using **HTTP**, port `80`, and path `/`. If the wizard requires resources that are not available, show the fields it permits and explain the remaining settings.
6. Review session persistence options **None**, **Client IP**, and **Client IP and protocol**. Explain that an inbound NAT rule targets a specific backend, unlike a load-balancing rule.
7. Return to **Basics** and review the **Internal** type and its private frontend. If no VNet exists yet, the VNet list can be empty.
8. Cancel or discard the wizard without creating the Load Balancer. Confirm that `lb-demo06` and `pip-lb-demo06` were not created in the resource group.

**Explain:** The frontend receives a flow, the rule maps it to a backend pool, and the health probe determines which backends are eligible. This is a configuration review, not a live load-balancing test. An HTTP probe needs an HTTP server that responds successfully; the SSH servers in Demo 3 do not provide that service.

## Demo 2: Review Application Gateway path-based routing

**Slides:** 17-19, 35

**Goal:** Show how a Layer 7 gateway can route requests by URL path, unlike a Layer 4 Load Balancer.

1. Open **Application gateways > Create**. Select the lab subscription and resource group, **West Europe**, name `agw-demo06`, and tier **Standard_v2**. Review the capacity and autoscaling choices; do not deploy the gateway.
2. Review a new VNet `vnet-agw-demo06` with address space `10.66.0.0/16` and a dedicated gateway subnet `snet-appgw` with range `10.66.0.0/24`. If creating the VNet would deploy it separately, cancel that action and review the fields only.
3. Under **Frontends**, review a public frontend and a new Standard public IP named `pip-agw-demo06`. Do not create the IP separately.
4. Under **Backends**, review two empty pools, `pool-images` and `pool-videos`. Select the option to add a backend pool without targets if available.
5. Under **Configuration**, review a routing rule `route-demo06` with priority `100`, a basic HTTP listener `listener-http` on port `80`, and HTTP backend settings `settings-http` on port `80`.
6. Review path-based routing with `pool-images` as the default pool, `/images/*` directed to `pool-images`, and `/videos/*` directed to `pool-videos`. Both paths use `settings-http`. If the portal requires intermediate configuration before showing a field, explain it using the diagram on slide 35.
7. Compare a multi-site listener, which uses hostnames, with path-based routing, which uses the URL path.
8. Discard the wizard without creating the gateway. Confirm that `agw-demo06` and `pip-agw-demo06` were not created.

**Explain:** This is a configuration review. Empty pools are not healthy web servers, and no actual request or backend health test is performed. A working path-based example requires reachable HTTP backends with appropriate content and health probes.

## Demo 3: Diagnose a connection with Network Watcher

**Slides:** 23-24, 26-30

**Goal:** Show that a route can remain valid while an NSG blocks traffic, then remove the blocking rule and confirm recovery.

### Prepare the environment

From the Module 06 directory in PowerShell, confirm the active subscription and deploy into the dedicated group:

```powershell
Get-AzContext
$adminPassword = Read-Host "Enter a unique VM administrator password" -AsSecureString
try {
    .\Deploy-NetworkMonitor.ps1 -ResourceGroupName "az104-demo06" `
        -Location "westeurope" -AdminPassword $adminPassword
}
finally {
    $adminPassword = $null
}
```

Wait for the deployment to succeed. The script deploys [main.bicep](./main.bicep); it does not deploy a Load Balancer, Application Gateway, public IP, or NAT Gateway. Do not redeploy during the demo, as that can overwrite manual changes.

| Resource | VNet / subnet | Private IP |
|---|---|---|
| `vmnm1`, `nic-vmnm1` | `vnet-nm1` / `snet-nm1` | `10.10.1.10` |
| `vmnm2`, `nic-vmnm2` | `vnet-nm2` / `snet-nm2` | `10.20.1.10` |

Confirm both VMs are **Running**, both VNet peerings are **Connected**, and **NetworkWatcherAgentLinux** succeeded on both VMs under **Extensions + applications**. Confirm Network Watcher is enabled in **West Europe**. The template does not configure explicit outbound Internet access; extension provisioning depends on the network and policy in your subscription. If needed, configure approved outbound access before proceeding. A NAT Gateway and public IP for each VNet is one paid option; NAT does not permit unsolicited inbound connections.

### Establish the baseline

1. Open **Network Watcher > Next hop**. Select `vmnm1`, source IP `10.10.1.10`, and destination IP `10.20.1.10`. Run the check. Expected next hop: **VirtualNetworkPeering**.
2. Open **Network Watcher > IP flow verify**. Select `vmnm1` and `nic-vmnm1`. Set protocol **TCP**, direction **Outbound**, local IP `10.10.1.10`, local port `60000`, remote IP `10.20.1.10`, and remote port `22`. Run the check. Expected: **Allowed**, normally by `AllowVnetOutBound`.
3. Open **Connection troubleshoot**. Select source VM `vmnm1`, destination `vmnm2` or IP `10.20.1.10`, protocol **TCP**, and destination port `22`. Select **Connectivity**, **NSG diagnostic**, and **Next hop**; leave **Port scanner** unchecked. Run the diagnostic tests. Expected: **Reachable**.

The TCP test checks connectivity to the SSH service; it does not require an SSH login. IP flow verify simulates NSG evaluation and does not prove that the destination service is listening.

### Block, diagnose, and repair

1. Open **nsg-nm1 > Outbound security rules > Add** and create:

   | Setting | Value |
   |---|---|
   | Name | `Demo-Deny-SSH-To-VM2` |
   | Source | IP address `10.10.1.10/32`, source ports `*` |
   | Destination | IP address `10.20.1.10/32`, destination port `22` |
   | Protocol / action | **TCP** / **Deny** |
   | Priority | `200` |

2. Wait for the rule to propagate. Rerun **IP flow verify** using the same settings. Expected: **Denied** by `Demo-Deny-SSH-To-VM2`.
3. Run a fresh **Connection troubleshoot** test. Expected: **Unreachable**. Rerun **Next hop**: it should still show **VirtualNetworkPeering**.
4. Open **Effective security rules** for `vmnm1` and `nic-vmnm1`. Compare the deny rule at priority `200` with the default `AllowVnetOutBound` at priority `65000`. A lower priority number is evaluated first.
5. Delete only `Demo-Deny-SSH-To-VM2`. After propagation, rerun IP flow verify and Connection troubleshoot. Expected: **Allowed** and **Reachable**.

**Explain:** Next hop describes routing; IP flow verify evaluates security rules; Connection troubleshoot runs a live connectivity test. A correct route does not override an NSG deny rule.

For portal-by-portal instructions, topology, and optional packet capture, use [Demo-NetworkWatcher.md](./Demo-NetworkWatcher.md). It uses the resource group name `network-monitor`; substitute `az104-demo06` or your chosen group. Packet capture files stored on a VM are not automatically downloaded in the portal.

**Troubleshooting:** Check the selected NIC and IPs, both VM states, peering status, extension provisioning, and outbound service connectivity. If the route is correct but the connection fails, inspect the reported NSG rules, guest firewall, and SSH service. Run a new connectivity test after changing the rule.

## Demo 4: Review Connection Monitor and VNet flow logs

**Slides:** 24-25

**Goal:** Compare continuous connection monitoring and traffic logs with the one-time diagnostics in Demo 3.

1. Open **Network Watcher > Connection monitor > Create**. Review a monitor named `cm-demo06` in **West Europe**, with source `vmnm1`, destination `10.20.1.10`, and a TCP test on port `22`. Review the test frequency, thresholds, agent, and Log Analytics workspace requirements.
2. Cancel without creating the monitor. Connection troubleshoot does not automatically create a monitoring history.
3. Open **Network Watcher > Flow logs > Create**. Review a **Virtual network** flow log targeting `vnet-nm1`, with a name such as `flow-demo06`. Review the storage account and retention settings.
4. Review the optional **Traffic analytics** settings and their Log Analytics workspace dependency. Explain that logs and analytics require traffic and processing time; they are not immediate.
5. Cancel without creating the flow log. Verify that no monitor or flow log was created by this walkthrough.

**Explain:** Connection Monitor performs repeated connectivity tests. VNet flow logs record IP traffic, and Traffic analytics processes flow data for analysis. New NSG flow logs can no longer be created; use VNet flow logs instead.

## Cleanup

1. Delete the `Demo-Deny-SSH-To-VM2` rule if it remains. Discard any unfinished portal wizards.
2. Confirm the subscription and inspect `az104-demo06`. Delete the resource group only if it contains only resources created for this demo. Verify the VMs, disks, and any optional NAT Gateways and public IPs were deleted.
3. If you created an optional packet capture, delete only the capture session you created after checking its target. Capture sessions can be stored with the regional Network Watcher outside the demo resource group.
4. Leave the shared or automatically created `NetworkWatcherRG` and its Network Watcher in place.

## Microsoft references

- [Choose a load-balancing service](https://learn.microsoft.com/azure/architecture/guide/technology-choices/load-balancing-overview)
- [Azure Load Balancer overview](https://learn.microsoft.com/azure/load-balancer/load-balancer-overview)
- [Application Gateway configuration](https://learn.microsoft.com/azure/application-gateway/configuration-overview)
- [IP flow verify](https://learn.microsoft.com/azure/network-watcher/ip-flow-verify-overview)
- [Connection troubleshoot](https://learn.microsoft.com/azure/network-watcher/connection-troubleshoot-overview)
- [Connection Monitor](https://learn.microsoft.com/azure/network-watcher/connection-monitor-overview)
- [Virtual network flow logs](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview)
