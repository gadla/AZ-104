targetScope = 'resourceGroup'

@description('Region for the demo resources.')
param location string = resourceGroup().location

@description('Administrator username for the VMs.')
param adminUsername string = 'azureadmin'

@secure()
@description('Administrator password for the VMs.')
param adminPassword string

@description('Size for the Linux VMs.')
param vmSize string = 'Standard_B2s'

var webServers = [
  { name: 'vm-images1', ip: '10.66.1.4', site: 'images' }
  { name: 'vm-images2', ip: '10.66.1.5', site: 'images' }
  { name: 'vm-video1', ip: '10.66.1.6', site: 'video' }
  { name: 'vm-video2', ip: '10.66.1.7', site: 'video' }
  { name: 'vm-contoso1', ip: '10.66.1.8', site: 'contoso' }
  { name: 'vm-contoso2', ip: '10.66.1.9', site: 'contoso' }
  { name: 'vm-fabrikam1', ip: '10.66.1.10', site: 'fabrikam' }
  { name: 'vm-fabrikam2', ip: '10.66.1.11', site: 'fabrikam' }
]

var cloudInit = '''#cloud-config
write_files:
  - path: /var/www/m06/index.html
    owner: root:root
    permissions: '0644'
    content: |
      Site: __SITE__ | VM: __VM_NAME__
  - path: /var/www/m06/__SITE__/index.html
    owner: root:root
    permissions: '0644'
    content: |
      Site: __SITE__ | VM: __VM_NAME__
  - path: /etc/systemd/system/m06-demo-http.service
    owner: root:root
    permissions: '0644'
    content: |
      [Unit]
      Description=AZ-104 Module 06 Application Gateway demo web server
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

resource publicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-m06-appgw'
  location: location
  zones: [
    '1'
    '2'
    '3'
  ]
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

resource webNsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-m06-appgw-web'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-AppGateway-HTTP'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.66.0.0/24'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '80'
        }
      }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-m06-appgw'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.66.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-appgw'
        properties: {
          addressPrefix: '10.66.0.0/24'
        }
      }
      {
        name: 'snet-web'
        properties: {
          addressPrefix: '10.66.1.0/24'
          networkSecurityGroup: {
            id: webNsg.id
          }
        }
      }
    ]
  }
}

resource nics 'Microsoft.Network/networkInterfaces@2023-11-01' = [for web in webServers: {
  name: 'nic-${web.name}'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: web.ip
          subnet: {
            id: resourceId('Microsoft.Network/virtualNetworks/subnets', vnet.name, 'snet-web')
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
      customData: base64(replace(replace(cloudInit, '__VM_NAME__', web.name), '__SITE__', web.site))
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
        name: 'disk-${web.name}'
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
      commandToExecute: 'timeout 600 cloud-init status --wait && systemctl is-active --quiet m06-demo-http && python3 -c "import urllib.request; expected = \'Site: ${web.site} | VM: ${web.name}\'; assert urllib.request.urlopen(\'http://127.0.0.1/\', timeout=5).read().decode().strip() == expected; assert urllib.request.urlopen(\'http://127.0.0.1/${web.site}/\', timeout=5).read().decode().strip() == expected"'
    }
  }
}]

output publicIpAddress string = publicIp.properties.ipAddress
