# Module 06 Demo Guide: Administer Network Traffic

Presentation: [AZ-104T00A-ENU-PowerPoint_06.pptx](./AZ-104T00A-ENU-PowerPoint_06.pptx).

This guide follows the presentation's demonstrations. Demo 1 manually configures a public Load Balancer. Demo 2 manually configures an Application Gateway for path-based and multi-site routing. Demo 3 tests Network Watcher. Demo 4 reviews monitoring and flow log settings without enabling them. Lab 06 on slides 32-35 provides a separate hands-on exercise.

| Demo | Slides | What participants will see |
|---|---|---|
| 1. Azure Load Balancer | 3, 6-13 | Manually configure a public Load Balancer and demonstrate health-probe failover. |
| 2. Application Gateway | 17-19, 35 | Configure and test path-based and multi-site routing. |
| 3. Network Watcher diagnostics | 23-24, 26-30 | Diagnose and repair a deliberately blocked connection. |
| 4. Connection Monitor and VNet flow logs | 24-25 | Compare continuous monitoring and flow logging with a one-time diagnostic test. |

## Prepare the lab

Use a dedicated non-production subscription with permission to deploy resources and run Network Watcher diagnostics. Install `Az.Accounts`, `Az.Resources`, and the Bicep CLI. The twelve default `Standard_B2s` VMs need 24 B-series vCPUs. VMs, disks, public IPs, and the manually created Application Gateway incur charges.

The script uses `rg-az104-m06-demo` for Demos 1 and 3 and `rg-az104-m06-appgw-demo` for Demo 2, both in West Europe. If either group already exists, inspect it before proceeding; do not use another person's resources. Do not connect these networks to production or open SSH or RDP to the Internet.

In PowerShell, navigate to the Module 06 directory. Check the tenant and subscription, then run the preparation script. It prompts once for the VM administrator password:

```powershell
Get-AzContext
$labPassword = Read-Host "Enter a unique password for the lab VMs" -AsSecureString
try {
    .\Deploy-Module06Lab.ps1 -AdminPassword $labPassword
}
finally {
    $labPassword = $null
}
```

Wait for all deployments to succeed. The script prepares the VMs, networks, public IPs, and NSGs, including the eight Application Gateway backends. You will configure the Load Balancer, its NSG rules, the Application Gateway, and DNS records manually. The script does not use VM Run Command. VM extensions automatically check web-service readiness; extension provisioning requires VM agent connectivity.

The script refuses to overwrite existing demo resources. If a deployment fails partway through, inspect the error and the resources already created before retrying; do not delete resources you do not own. If quota requires a different VM size, add `-VmSize "<size>"` to the script. The Application Gateway public IP uses availability zones 1, 2, and 3; another region must support those zones.

![Public Load Balancer demo topology](./Module-06-Public-Load-Balancer.png)

## Demo 1: Configure a public Azure Load Balancer

**Slides:** 3, 6-13

**Goal:** Manually configure a public frontend, backend pool, health probe, load-balancing rule, and NSG rules. Then observe how a failed backend is removed from new connections.

The web VMs use `vnet-m06-lb / snet-web`: `vm-m06-web1` is `10.60.0.4` and `vm-m06-web2` is `10.60.0.5`. Neither VM has a public IP. Confirm both are **Running** and, for new full deployments, **Extensions + applications** shows `validate-m06-web` succeeded on each VM. The network-only option does not add this extension; use the Load Balancer health probes to check previously deployed VMs.

The prepared public IP is `pip-m06-lb`. The unassociated NSG `nsg-m06-web` has no custom rules, but Azure's default rules are present. If an extension fails, inspect its portal status and check the VM agent's required Azure connectivity.

### Create the Load Balancer

1. **Start creating the Load Balancer.**
   - In the Azure portal, search for **Load balancers**, open it, and select **Create**.
   - On **Basics**, select the demo subscription and `rg-az104-m06-demo`.
   - Enter name `lb-m06-demo`, region **West Europe**, SKU **Standard**, type **Public**, and tier **Regional**.
2. **Associate the public IP with the frontend.**
   - Select **Next: Frontend IP configuration > Add a frontend IP configuration**.
   - Enter `frontend-web`, select **IPv4** and **IP address**, and select the existing public IP `pip-m06-lb`.
   - Select **Add**, then **Review + create > Create**. Wait for deployment and select **Go to resource**.
   - Open **Frontend IP configuration** and confirm `frontend-web` uses `pip-m06-lb`. The Load Balancer and its frontend are created together; the public IP itself was created during preparation.

### Configure and associate the NSG

1. Open the deployed `nsg-m06-web`. Under **Inbound security rules**, verify there are no custom rules. Azure's default rules, including `AllowAzureLoadBalancerInBound` and `DenyAllInBound`, are present automatically.
2. Open **nsg-m06-web > Inbound security rules > Add**. Create a probe rule:

   | Setting | Value |
   |---|---|
   | Source | **Service Tag**, `AzureLoadBalancer` |
   | Source port ranges | `*` |
   | Destination | **Any** |
   | Service / destination port | **Custom**, `80` |
   | Protocol / action | **TCP** / **Allow** |
   | Priority / name | `100` / `Allow-LB-Probe` |

3. Add a second inbound rule for the browser:

   | Setting | Value |
   |---|---|
   | Source | **My IP address**, or **IP Addresses** with your approved public IPv4 address and `/32` |
   | Source port ranges | `*` |
   | Destination | **Any** |
   | Service / destination port | **Custom**, `80` |
   | Protocol / action | **TCP** / **Allow** |
   | Priority / name | `200` / `Allow-HTTP-Client` |

   Confirm the detected address is the public IPv4 address used by your browser. If a proxy or VPN uses a different egress address, use its approved address or narrow classroom range instead. Do not use **Any** or **Internet** as the client source.
4. Open **nsg-m06-web > Subnets > Associate**. Select `vnet-m06-lb` and `snet-web`, then save. Confirm the subnet association. Do not add an SSH or RDP rule.

### Configure the Load Balancer

1. **Create the backend pool and add the VMs.**
   - On `lb-m06-demo`, open **Backend pools > Add**.
   - Enter `pool-web`, select `vnet-m06-lb`, and choose **NIC** for the backend pool configuration.
   - Add the following VM network interface IP configurations:

   | VM | Network interface | IP configuration | Private IP |
   |---|---|---|---|
   | `vm-m06-web1` | `nic-m06-web1` | `ipconfig1` | `10.60.0.4` |
   | `vm-m06-web2` | `nic-m06-web2` | `ipconfig1` | `10.60.0.5` |

   - Save and confirm both entries appear in `pool-web`. If the portal requires you to save the pool before adding members, reopen **Backend pools > pool-web**, add them, and save again. The pool contains the VMs' NIC IP configurations, not their public IPs.
2. **Create the health probe.**
   - On `lb-m06-demo`, open **Health probes > Add**.
   - Configure the fields shown in the **Add health probe** pane:

   | Setting | Value |
   |---|---|
   | Name | `rule-http` |
   | Protocol | **TCP** |
   | Port | `80` |
   | Interval (seconds) | `5` |
   | Used by | **Not used** |

   - **Used by** changes when the probe is selected in a load-balancing rule. Select **Add** and confirm `rule-http` appears in the health probes list.
3. **Create the load-balancing rule.**
   - On `lb-m06-demo`, open **Load balancing rules > Add**.
   - Enter the following settings:

   | Setting | Value |
   |---|---|
   | Name | `rule-http` |
   | Frontend / backend pool | `frontend-web` / `pool-web` |
   | Protocol / port / backend port | **TCP** / `80` / `80` |
   | Health probe | `rule-http` |
   | Session persistence | **None** |
   | Floating IP | **Disabled** |

   - Leave outbound SNAT at the recommended option to use explicit outbound rules. This demo does not configure outbound Internet access. Select **Add** and confirm `rule-http` appears.

   The health probe and the load-balancing rule are separate resources, even though both are named `rule-http`. The rule connects the probe to `pool-web`, so Azure can decide which backend VMs receive new connections.
4. Copy the public IP address from **Frontend IP configuration** or `pip-m06-lb` for the connectivity test.

### Test traffic and health-probe failover

1. From the approved client, browse to `http://<frontend-public-ip>/`. Expect `Hello from vm-m06-web1` or `Hello from vm-m06-web2`. Allow time for probes to mark the backends healthy. This is HTTP for a temporary lab, not a production HTTPS configuration.
2. Open **vm-m06-web1 > Overview** and select **Stop**. Confirm the action and wait for the VM to stop. VM B remains running.
3. Wait for the health probe to detect the stopped VM. Make new HTTP connections to the frontend; they should now return `Hello from vm-m06-web2`. For example, on an approved Windows client:

   ```powershell
   $loadBalancerIp = Read-Host "Enter the load balancer public IP"
   1..10 | ForEach-Object {
       curl.exe --fail --silent --show-error --http1.1 -H "Connection: close" "http://$loadBalancerIp/"
   }
   ```

   Azure Load Balancer distributes flows, not individual HTTP requests. Repeated connections from one client are not guaranteed to alternate between VMs.
4. On **vm-m06-web1 > Overview**, select **Start**. Allow time for the VM to start and the health probe to detect it. The web service starts automatically.

**Troubleshooting:** Check VM and readiness-extension status, backend health, pool membership, TCP port `80`, subnet NSG association and rules, and the client's actual public IPv4 address. A subscription policy can block the public IP or other resources. Do not broaden the client NSG rule to troubleshoot.

**Explain:** The frontend receives TCP connections. The rule selects the backend pool, and the TCP health probe checks whether each VM accepts connections on port `80`. It does not verify the web page's content. Application Gateway instead operates at Layer 7 and can route based on HTTP paths.

## Demo 2: Configure Application Gateway routing

**Slides:** 17-19, 35

**Goal:** Route HTTP requests by hostname and URL path to four backend pools.

The preparation script creates `rg-az104-m06-appgw-demo`, VNet `vnet-m06-appgw` (`10.66.0.0/16`), a dedicated gateway subnet `snet-appgw` (`10.66.0.0/24`), and a web subnet `snet-web` (`10.66.1.0/24`). It creates the Standard static public IP `pip-m06-appgw`, but not the Application Gateway or DNS records. The eight VMs have no public IPs. Their subnet NSG permits HTTP from the gateway subnet.

Confirm all eight VMs are **Running** and each VM's **Extensions + applications** shows `validate-m06-web` succeeded. The web service and site pages are prepared automatically. You do not need to run commands on the VMs.

### Create the DNS records

1. Open `pip-m06-appgw` in `rg-az104-m06-appgw-demo` and copy its public IP address.
2. Open the existing Azure DNS zone `gadla-hybrid.net`. Check that the names below do not already belong to another service. Do not overwrite existing records.
3. Add three **A** records with TTL `300` seconds, each pointing to the copied public IP:

   | Record name | Full hostname |
   |---|---|
   | `path` | `path.gadla-hybrid.net` |
   | `contoso` | `contoso.gadla-hybrid.net` |
   | `fabrikam` | `fabrikam.gadla-hybrid.net` |

4. Verify the records resolve to the public IP after DNS propagation. The domain's public DNS delegation must point to this Azure DNS zone.

### Create the Application Gateway

1. Open **Application gateways > Create**. On **Basics**, enter:

   | Setting | Value |
   |---|---|
   | Subscription | Your selected lab subscription |
   | Resource group | `rg-az104-m06-appgw-demo` |
   | Application gateway name | `agw-m06-demo` |
   | Region | **West Europe** |
   | Tier | **Basic** |
   | Enable Confidential Application Gateway | Unchecked |
   | IP address type | **IPv4 only** |
   | HTTP2 | **Enabled** |
   | FIPS mode 140-2 | **Disabled** |
   | Virtual network | `vnet-m06-appgw` |
   | Subnet | `snet-appgw` |

   **Basic** is a preview tier and requires the subscription to have access to the preview. If the portal does not offer a configuration needed by this demo, select **Standard V2** instead.
2. Select **Next: Frontends**.
3. On **Frontends**, select a **Public** frontend and the existing public IP `pip-m06-appgw`.
4. On **Backends**, add the four pools below. For each pool, select the two corresponding VMs or their NIC IP configurations as targets. Verify that every pool contains only its two intended VMs.

   | Backend pool | VMs | Private IPs |
   |---|---|---|
   | `pool-images` | `vm-images1`, `vm-images2` | `10.66.1.4`, `10.66.1.5` |
   | `pool-video` | `vm-video1`, `vm-video2` | `10.66.1.6`, `10.66.1.7` |
   | `pool-contoso` | `vm-contoso1`, `vm-contoso2` | `10.66.1.8`, `10.66.1.9` |
   | `pool-fabrikam` | `vm-fabrikam1`, `vm-fabrikam2` | `10.66.1.10`, `10.66.1.11` |

5. On **Configuration**, select **Add a routing rule** for the path-based site:
   - Enter rule name `rule-path` and priority `100`.
   - On **Listener**, enter `listener-path`, select the public frontend and **HTTP** port `80`, then select listener type **Multiple sites** and hostname `path.gadla-hybrid.net`.
   - On **Backend targets**, select:

     | Setting | Value |
     |---|---|
     | Target type | **Backend pool(s)** |
     | Backend pool | `pool-images` |
     | Backend settings | `settings-http` |

   - To create `settings-http`, select **Add new** below **Backend settings** and enter:

     | Setting | Value |
     |---|---|
     | Backend settings name | `settings-http` |
     | Backend protocol | **HTTP** |
     | Backend port | `80` |
     | Cookie-based affinity | **Disable** |
     | Connection draining | **Disable** |
     | Dedicated backend connection | **Disable** |
     | Request time-out (seconds) | `20` |
     | Override backend path | Leave empty |
     | Override with new host name | **No** |
     | Create custom probes | Leave disabled; use the default probe |

   - Save the backend setting and select `settings-http`.
   - Under **Path-based routing**, select **Add multiple targets to create a path-based rule**. Add the following entries:

     | Path | Target name | Backend setting name | Backend pool |
     |---|---|---|---|
     | `/images/*` | `images` | `settings-http` | `pool-images` |
     | `/video/*` | `video` | `settings-http` | `pool-video` |

   - Save each path entry, confirm both appear under **Path based rules**, and select **Add** to save the routing rule. `pool-images` is also the default for paths that do not match an entry.
6. Create two **new routing rules**, one for each site:
   - On **Configuration**, select **Add a routing rule**. Enter the rule name and priority, then configure the **Listener** and **Backend targets** tabs using the Contoso values below.
   - Select **Add** to save the Contoso rule.
   - Select **Add a routing rule** again. Repeat using the Fabrikam values, then select **Add**.

   | Setting | Contoso rule | Fabrikam rule |
   |---|---|---|
   | Rule name | `rule-contoso` | `rule-fabrikam` |
   | Priority | `200` | `300` |
   | Listener name | `listener-contoso` | `listener-fabrikam` |
   | Frontend IP | **Public** | **Public** |
   | Protocol / port | **HTTP** / `80` | **HTTP** / `80` |
   | Listener type | **Multiple sites** | **Multiple sites** |
   | Host name | `contoso.gadla-hybrid.net` | `fabrikam.gadla-hybrid.net` |
   | Target type | **Backend pool(s)** | **Backend pool(s)** |
   | Backend pool | `pool-contoso` | `pool-fabrikam` |
   | Backend settings | `settings-http` | `settings-http` |

   Use the existing `settings-http` for both rules. Do not add path-based targets to these rules.

7. Select **Review + create > Create**. Wait for deployment, then open the gateway. Under **Backend health**, wait for all eight targets to show **Healthy**. The default probe requests `/`; every VM serves a successful response at that path.

**This will take a while, take a short coffee break here!!**

### Test path-based and multi-site routing

From a client that resolves the DNS records, browse to each URL:

| URL | Expected page |
|---|---|
| `http://path.gadla-hybrid.net/images/` | `Site: images` and `vm-images1` or `vm-images2` |
| `http://path.gadla-hybrid.net/video/` | `Site: video` and `vm-video1` or `vm-video2` |
| `http://contoso.gadla-hybrid.net/` | `Site: contoso` and `vm-contoso1` or `vm-contoso2` |
| `http://fabrikam.gadla-hybrid.net/` | `Site: fabrikam` and `vm-fabrikam1` or `vm-fabrikam2` |

The hostname selects the listener; for `path.gadla-hybrid.net`, the URL path selects the backend pool. Requests may not alternate between VMs. The gateway also sends unmatched paths on the path listener to `pool-images`, its default backend.

**Troubleshooting:** Verify the DNS records and public IP, listener hostnames, rule priorities and path patterns, backend pool membership, and **Backend health**. Check the VM readiness extensions, the web subnet NSG, and port `80`. DNS and gateway deployment changes can take time to propagate. HTTP is for this temporary lab, not a production HTTPS configuration.

## Demo 3: Diagnose a connection with Network Watcher

**Slides:** 23-24, 26-30

**Goal:** Show that a route can remain valid while an NSG blocks traffic, then remove the blocking rule and confirm recovery.

Confirm `vmnm1` (`10.10.1.10`) and `vmnm2` (`10.20.1.10`) are **Running**, both peerings are **Connected**, and their `NetworkWatcherAgentLinux` extensions succeeded. Confirm Network Watcher is enabled in West Europe. Extension provisioning depends on the subscription's network policies and outbound connectivity.

### Establish the baseline

1. In the Azure portal's top search bar, search for **Network Watcher** and select the **Network Watcher** service, not the `NetworkWatcher_westeurope` resource. Under **Network diagnostic tools**, select **Next hop**.
   - Select your subscription, resource group `rg-az104-m06-demo`, VM `vmnm1`, and network interface `nic-vmnm1`.
   - Enter source IP `10.10.1.10` and destination IP `10.20.1.10`. Select **Next hop** to run the check. Expected next hop: **VirtualNetworkPeering**.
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

For portal-by-portal instructions, topology, and optional packet capture, use [Demo-NetworkWatcher.md](./Demo-NetworkWatcher.md). Substitute your chosen resource group name if different. Packet capture files stored on a VM are not automatically downloaded in the portal.

**Troubleshooting:** Check the selected NIC and IPs, both VM states, peering status, extension provisioning, and outbound service connectivity. If the route is correct but the connection fails, inspect the reported NSG rules, guest firewall, and SSH service. Run a new connectivity test after changing the rule.

## Demo 4: Review Connection Monitor and VNet flow logs

**Slides:** 24-25

**Goal:** Compare continuous connection monitoring and traffic logs with the one-time diagnostics in Demo 3.

1. Open **Network Watcher > Connection monitor > Create**. On **Basics**, enter monitor name `cm-demo06`, select your subscription and **West Europe**, and review the Log Analytics workspace selection. Select **Next: Test groups**.
   - Add a test group named `tg-vm-connectivity`.
   - Under **Sources**, select **Add sources**, choose Azure endpoint `vmnm1` in `rg-az104-m06-demo`, and select **Done**. Confirm its extension status is **Enabled**.
   - Under **Test configurations**, select **Add Test configuration**. Create `tcp-ssh` with protocol **TCP**, destination port `22`, and test frequency **1 minute**. Review the success thresholds; leave **Listen on port** unchecked because `vmnm2` already runs SSH. Save the test configuration.
   - Under **Destinations**, select **Add destinations**, choose Azure endpoint `vmnm2` (`10.20.1.10`), and select **Done**.
   - Review the source, test configuration, and destination together. The test group defines what would be monitored; no continuous monitoring starts until the monitor is created.
2. Cancel without creating the monitor. Connection troubleshoot does not automatically create a monitoring history.
3. Open **Network Watcher > Flow logs > Create**. Review a **Virtual network** flow log targeting `vnet-nm1`, with a name such as `flow-demo06`. Review the storage account and retention settings.
4. Review the optional **Traffic analytics** settings and their Log Analytics workspace dependency. Explain that logs and analytics require traffic and processing time; they are not immediate.
5. Cancel without creating the flow log. Verify that no monitor or flow log was created by this walkthrough.

**Explain:** Connection Monitor performs repeated connectivity tests. VNet flow logs record IP traffic, and Traffic analytics processes flow data for analysis. New NSG flow logs can no longer be created; use VNet flow logs instead.

## Cleanup

1. Delete the `Demo-Deny-SSH-To-VM2` rule if it remains. Discard any unfinished portal wizards.
2. In the existing `gadla-hybrid.net` zone, remove only the three DNS records you created for Demo 2, after verifying their names and values. Do not delete the DNS zone.
3. Confirm the subscription and inspect `rg-az104-m06-demo` and `rg-az104-m06-appgw-demo`. Delete each resource group only if it contains only resources created for this demo. Verify the VMs, disks, Application Gateway, and public IPs were deleted.
4. If you created an optional packet capture, delete only the capture session you created after checking its target. Capture sessions can be stored with the regional Network Watcher outside the demo resource group.
5. Leave the shared or automatically created `NetworkWatcherRG` and its Network Watcher in place.

## Microsoft references

- [Choose a load-balancing service](https://learn.microsoft.com/azure/architecture/guide/technology-choices/load-balancing-overview)
- [Azure Load Balancer overview](https://learn.microsoft.com/azure/load-balancer/load-balancer-overview)
- [Application Gateway configuration](https://learn.microsoft.com/azure/application-gateway/configuration-overview)
- [Application Gateway Basic preview](https://learn.microsoft.com/azure/application-gateway/deploy-basic-portal)
- [IP flow verify](https://learn.microsoft.com/azure/network-watcher/ip-flow-verify-overview)
- [Connection troubleshoot](https://learn.microsoft.com/azure/network-watcher/connection-troubleshoot-overview)
- [Connection Monitor](https://learn.microsoft.com/azure/network-watcher/connection-monitor-overview)
- [Virtual network flow logs](https://learn.microsoft.com/azure/network-watcher/vnet-flow-logs-overview)
