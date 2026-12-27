targetScope = 'resourceGroup'

param location string = resourceGroup().location
param vmSize string = 'Standard_B2s'
param adminUsername string = 'azureadmin'

@secure()
param adminPassword string

var networks = [
  {
    name: 'a'
    prefix: '10.50.0.0/16'
    subnet: '10.50.1.0/24'
    ip: '10.50.1.4'
  }
  {
    name: 'b'
    prefix: '10.51.0.0/16'
    subnet: '10.51.1.0/24'
    ip: '10.51.1.4'
  }
]

var labIcmpRules = [for (flow, i) in [
  { source: '10.50.1.4', destination: '10.51.1.4', direction: 'Inbound' }
  { source: '10.51.1.4', destination: '10.50.1.4', direction: 'Inbound' }
  { source: '10.50.1.4', destination: '10.51.1.4', direction: 'Outbound' }
  { source: '10.51.1.4', destination: '10.50.1.4', direction: 'Outbound' }
]: {
  name: 'Allow-Lab-Icmp-${i}'
  properties: {
    priority: 110 + i
    direction: flow.direction
    access: 'Allow'
    protocol: 'Icmp'
    sourcePortRange: '*'
    destinationPortRange: '*'
    sourceAddressPrefix: flow.source
    destinationAddressPrefix: flow.destination
  }
}]

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-m05-demo'
  location: location
  properties: {
    securityRules: concat([
      {
        name: 'Deny-Internet-Inbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ], labIcmpRules)
  }
}

resource vnets 'Microsoft.Network/virtualNetworks@2023-11-01' = [
  for (network, i) in networks: {
    name: 'vnet-m05-${network.name}'
    location: location
    properties: {
      addressSpace: {
        addressPrefixes: [
          network.prefix
        ]
      }
      subnets: [
        {
          name: 'snet-demo'
          properties: {
            addressPrefix: network.subnet
            defaultOutboundAccess: false
            networkSecurityGroup: {
              id: nsg.id
            }
            routeTable: {
              id: routeTables[i].id
            }
          }
        }
      ]
    }
  }
]

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-m05-hub'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.52.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-nva'
        properties: {
          addressPrefix: '10.52.1.0/24'
          defaultOutboundAccess: false
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
    ]
  }
}

@batchSize(1)
resource hubPeerings 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = [
  for (network, i) in networks: {
    parent: hubVnet
    name: 'hub-to-${network.name}'
    properties: {
      remoteVirtualNetwork: {
        id: vnets[i].id
      }
      allowVirtualNetworkAccess: true
      allowForwardedTraffic: true
    }
  }
]

@batchSize(1)
resource spokePeerings 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = [
  for (network, i) in networks: {
    parent: vnets[i]
    name: '${network.name}-to-hub'
    properties: {
      remoteVirtualNetwork: {
        id: hubVnet.id
      }
      allowVirtualNetworkAccess: true
      allowForwardedTraffic: true
    }
    dependsOn: [
      hubPeerings
    ]
  }
]

resource publicIps 'Microsoft.Network/publicIPAddresses@2023-11-01' = [
  for network in networks: {
    name: 'pip-m05-${network.name}'
    location: location
    sku: {
      name: 'Standard'
    }
    properties: {
      publicIPAllocationMethod: 'Static'
    }
  }
]

resource nics 'Microsoft.Network/networkInterfaces@2023-11-01' = [
  for (network, i) in networks: {
    name: 'nic-m05-${network.name}'
    location: location
    properties: {
      ipConfigurations: [
        {
          name: 'ipconfig1'
          properties: {
            privateIPAllocationMethod: 'Static'
            privateIPAddress: network.ip
            subnet: {
              id: vnets[i].properties.subnets[0].id
            }
            publicIPAddress: {
              id: publicIps[i].id
            }
          }
        }
      ]
    }
  }
]

resource nvaPublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-m05-nva'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nvaNic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-m05-nva'
  location: location
  properties: {
    enableIPForwarding: true
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.52.1.4'
          subnet: {
            id: hubVnet.properties.subnets[0].id
          }
          publicIPAddress: {
            id: nvaPublicIp.id
          }
        }
      }
    ]
  }
}

resource nva 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-m05-nva'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: 'Standard_B1s'
    }
    osProfile: {
      computerName: 'vm-m05-nva'
      adminUsername: adminUsername
      adminPassword: adminPassword
      customData: base64('''
#cloud-config
write_files:
  - path: /etc/sysctl.d/99-az104-forwarding.conf
    permissions: '0644'
    content: |
      net.ipv4.ip_forward = 1
runcmd:
  - [sysctl, -w, net.ipv4.ip_forward=1]
''')
      linuxConfiguration: {
        disablePasswordAuthentication: false
        provisionVMAgent: true
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'Standard_LRS'
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nvaNic.id
        }
      ]
    }
  }
}

resource validateNva 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: nva
  name: 'validate-nva-forwarding'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'cloud-init status --wait && test "$(sysctl -n net.ipv4.ip_forward)" = 1 && grep -Fxq "net.ipv4.ip_forward = 1" /etc/sysctl.d/99-az104-forwarding.conf && echo "NVA forwarding verified."'
    }
  }
}

resource vms 'Microsoft.Compute/virtualMachines@2024-03-01' = [
  for (network, i) in networks: {
    name: 'vm-m05-${network.name}'
    location: location
    identity: network.name == 'a' ? {
      type: 'SystemAssigned'
    } : null
    properties: {
      hardwareProfile: {
        vmSize: vmSize
      }
      osProfile: {
        computerName: 'vm-m05-${network.name}'
        adminUsername: adminUsername
        adminPassword: adminPassword
        windowsConfiguration: {
          provisionVMAgent: true
          enableAutomaticUpdates: true
        }
      }
      storageProfile: {
        imageReference: {
          publisher: 'MicrosoftWindowsServer'
          offer: 'WindowsServer'
          sku: '2022-datacenter-g2'
          version: 'latest'
        }
        osDisk: {
          createOption: 'FromImage'
          managedDisk: {
            storageAccountType: 'Standard_LRS'
          }
        }
      }
      networkProfile: {
        networkInterfaces: [
          {
            id: nics[i].id
          }
        ]
      }
    }
  }
]

resource watcherAgent 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vms[0]
  name: 'NetworkWatcherAgentWindows'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.NetworkWatcher'
    type: 'NetworkWatcherAgentWindows'
    typeHandlerVersion: '1.4'
    autoUpgradeMinorVersion: true
  }
}

resource allowLabIcmp 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vms[1]
  name: 'allow-lab-icmp'
  location: location
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'powershell.exe -NoProfile -NonInteractive -Command "New-NetFirewallRule -Name AZ104DemoIcmp -DisplayName AZ104DemoIcmp -Direction Inbound -Action Allow -Protocol ICMPv4 -IcmpType 8 -RemoteAddress 10.50.1.4 -Profile Any -ErrorAction Stop"'
    }
  }
}

resource allowLabIcmpA 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = {
  parent: vms[0]
  name: 'allow-lab-icmp'
  location: location
  properties: {
    publisher: 'Microsoft.Compute'
    type: 'CustomScriptExtension'
    typeHandlerVersion: '1.10'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'powershell.exe -NoProfile -NonInteractive -Command "New-NetFirewallRule -Name AZ104DemoIcmp -DisplayName AZ104DemoIcmp -Direction Inbound -Action Allow -Protocol ICMPv4 -IcmpType 8 -RemoteAddress 10.51.1.4 -Profile Any -ErrorAction Stop"'
    }
  }
}

resource routeTables 'Microsoft.Network/routeTables@2023-11-01' = [
  for name in ['a', 'b']: {
    name: 'rt-m05-${name}'
    location: location
    properties: {
      routes: []
    }
  }
]

resource privateStorage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'm05priv${uniqueString(resourceGroup().id)}'
  location: location
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
    }
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: privateStorage
  name: 'default'
}

resource demoContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blobService
  name: 'demo'
  properties: {
    publicAccess: 'None'
  }
}

resource blobContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: demoContainer
  name: guid(demoContainer.id, vms[0].id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
    principalId: vms[0].identity.principalId
    principalType: 'ServicePrincipal'
  }
}

output privateEndpointStorageAccount string = privateStorage.name
