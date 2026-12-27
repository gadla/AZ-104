targetScope = 'subscription'

@description('Azure region for the demo resources.')
param location string = 'westeurope'

@description('VM administrator username.')
param adminUsername string = 'azureadmin'

@secure()
@description('SSH public key for both Linux VMs. Never provide a private key.')
param adminSshPublicKey string

@description('VM size. Override if Standard_B1s is unavailable in the selected region.')
param vmSize string = 'Standard_B1s'

var resourceGroupName = 'rg-az104-m04-nsg-asg-demo'

resource demoResourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
}

module demoResources './resources.bicep' = {
  name: 'deploy-m04-nsg-asg-demo'
  scope: demoResourceGroup
  params: {
    location: location
    adminUsername: adminUsername
    adminSshPublicKey: adminSshPublicKey
    vmSize: vmSize
  }
}

output resourceGroupName string = demoResourceGroup.name
output virtualNetworkName string = demoResources.outputs.virtualNetworkName
output nsgName string = demoResources.outputs.nsgName
output web1VmName string = demoResources.outputs.web1VmName
output web1PrivateIp string = demoResources.outputs.web1PrivateIp
output web1PublicIp string = demoResources.outputs.web1PublicIp
output web2VmName string = demoResources.outputs.web2VmName
output web2PrivateIp string = demoResources.outputs.web2PrivateIp
output web2PublicIp string = demoResources.outputs.web2PublicIp
