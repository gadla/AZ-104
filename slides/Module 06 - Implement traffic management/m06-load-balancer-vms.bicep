targetScope = 'resourceGroup'

@description('Region for the demo resources.')
param location string = resourceGroup().location

@description('Administrator username for both VMs.')
param adminUsername string = 'azureadmin'

@secure()
@description('Administrator password for both VMs.')
param adminPassword string

@description('Size for both Linux VMs.')
param vmSize string = 'Standard_B2s'

var webServers = [
  {
    name: 'vm-m06-web1'
    nicName: 'nic-m06-web1'
    ip: '10.60.0.4'
  }
  {
    name: 'vm-m06-web2'
    nicName: 'nic-m06-web2'
    ip: '10.60.0.5'
  }
]

var cloudInit = '''#cloud-config
write_files:
  - path: /var/www/m06/index.html
    owner: root:root
    permissions: '0644'
    content: |
      Hello from __VM_NAME__
  - path: /etc/systemd/system/m06-demo-http.service
    owner: root:root
    permissions: '0644'
    content: |
      [Unit]
      Description=AZ-104 Module 06 demo web server
      After=network.target

      [Service]
      Type=simple
      ExecStart=/usr/bin/python3 -m http.server 80 --bind 0.0.0.0 --directory /var/www/m06
      Restart=on-failure

      [Install]
      WantedBy=multi-user.target
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, enable, --now, m06-demo-http.service]
'''

module loadBalancerNetwork './m06-load-balancer-network.bicep' = {
  name: 'm06-lb-support'
  params: {
    location: location
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-m06-lb'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.60.0.0/22'
      ]
    }
  }
}

resource webSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-11-01' = {
  parent: vnet
  name: 'snet-web'
  properties: {
    addressPrefix: '10.60.0.0/24'
  }
}

resource nics 'Microsoft.Network/networkInterfaces@2023-11-01' = [for web in webServers: {
  name: web.nicName
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: web.ip
          subnet: {
            id: webSubnet.id
          }
        }
      }
    ]
  }
}]

resource vms 'Microsoft.Compute/virtualMachines@2024-03-01' = [for (web, i) in webServers: {
  name: web.name
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: web.name
      adminUsername: adminUsername
      adminPassword: adminPassword
      customData: base64(replace(cloudInit, '__VM_NAME__', web.name))
      linuxConfiguration: {
        provisionVMAgent: true
        disablePasswordAuthentication: false
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: 'ubuntu-24_04-lts'
        sku: 'server'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nics[i].id
          properties: {
            primary: true
          }
        }
      ]
    }
  }
}]

resource webValidation 'Microsoft.Compute/virtualMachines/extensions@2024-03-01' = [for (web, i) in webServers: {
  parent: vms[i]
  name: 'validate-m06-web'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    settings: {
      commandToExecute: 'timeout 600 cloud-init status --wait && systemctl is-active --quiet m06-demo-http && python3 -c "import urllib.request; assert urllib.request.urlopen(\'http://127.0.0.1/\', timeout=5).read().decode().strip() == \'Hello from ${web.name}\'"'
    }
  }
}]
