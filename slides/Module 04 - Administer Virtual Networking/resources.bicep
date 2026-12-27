targetScope = 'resourceGroup'

@description('Azure region for the demo resources.')
param location string

@description('VM administrator username.')
param adminUsername string

@secure()
@description('SSH public key for both Linux VMs. Never provide a private key.')
param adminSshPublicKey string

@description('Size for both Linux VMs.')
param vmSize string

var virtualNetworkName = 'vnet-m04-nsg-asg-demo'
var web1PrivateIp = '10.20.10.4'
var web2PrivateIp = '10.20.10.5'

var web1CloudInit = '''#cloud-config
write_files:
  - path: /var/www/html/index.html
    owner: root:root
    permissions: '0644'
    content: |
      Hello, World from vm-m04-web1.
  - path: /etc/systemd/system/az104-demo-http.service
    owner: root:root
    permissions: '0644'
    content: |
      [Unit]
      Description=AZ-104 Module 04 demo web server
      After=network.target

      [Service]
      Type=simple
      ExecStart=/usr/bin/python3 -m http.server 80 --directory /var/www/html
      Restart=on-failure

      [Install]
      WantedBy=multi-user.target
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, enable, --now, az104-demo-http.service]
'''

var web2CloudInit = '''#cloud-config
write_files:
  - path: /var/www/html/index.html
    owner: root:root
    permissions: '0644'
    content: |
      Hello, World from vm-m04-web2.
  - path: /etc/systemd/system/az104-demo-http.service
    owner: root:root
    permissions: '0644'
    content: |
      [Unit]
      Description=AZ-104 Module 04 demo web server
      After=network.target

      [Service]
      Type=simple
      ExecStart=/usr/bin/python3 -m http.server 80 --directory /var/www/html
      Restart=on-failure

      [Install]
      WantedBy=multi-user.target
runcmd:
  - [systemctl, daemon-reload]
  - [systemctl, enable, --now, az104-demo-http.service]
'''

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-m04-web'
  location: location
  properties: {}
}

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: virtualNetworkName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.20.0.0/16'
      ]
    }
  }
}

resource webSubnet 'Microsoft.Network/virtualNetworks/subnets@2023-11-01' = {
  parent: virtualNetwork
  name: 'snet-web'
  properties: {
    addressPrefix: '10.20.10.0/24'
    networkSecurityGroup: {
      id: nsg.id
    }
  }
}

resource web1PublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-m04-web1'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

resource web2PublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-m04-web2'
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

resource web1Nic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-m04-web1'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: web1PrivateIp
          subnet: {
            id: webSubnet.id
          }
          publicIPAddress: {
            id: web1PublicIp.id
          }
        }
      }
    ]
  }
}

resource web2Nic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-m04-web2'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Static'
          privateIPAddress: web2PrivateIp
          subnet: {
            id: webSubnet.id
          }
          publicIPAddress: {
            id: web2PublicIp.id
          }
        }
      }
    ]
  }
}

resource web1Vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-m04-web1'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-m04-web1'
      adminUsername: adminUsername
      customData: base64(web1CloudInit)
      linuxConfiguration: {
        disablePasswordAuthentication: true
        provisionVMAgent: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminSshPublicKey
            }
          ]
        }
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
          id: web1Nic.id
        }
      ]
    }
  }
}

resource web2Vm 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-m04-web2'
  location: location
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-m04-web2'
      adminUsername: adminUsername
      customData: base64(web2CloudInit)
      linuxConfiguration: {
        disablePasswordAuthentication: true
        provisionVMAgent: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminSshPublicKey
            }
          ]
        }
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
          id: web2Nic.id
        }
      ]
    }
  }
}

output virtualNetworkName string = virtualNetwork.name
output nsgName string = nsg.name
output web1VmName string = web1Vm.name
output web1PrivateIp string = web1PrivateIp
output web1PublicIp string = web1PublicIp.properties.ipAddress
output web2VmName string = web2Vm.name
output web2PrivateIp string = web2PrivateIp
output web2PublicIp string = web2PublicIp.properties.ipAddress
