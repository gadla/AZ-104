targetScope = 'subscription'

@description('Azure region for the demo resources.')
param location string = 'westeurope'

@description('Size for both Windows VMs.')
param vmSize string = 'Standard_B2s'

@secure()
@description('Administrator password for the VMs.')
param adminPassword string

resource demoGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-az104-m05-demo'
  location: location
}

module lab './m05-resources.bicep' = {
  name: 'deploy-m05-demo'
  scope: demoGroup
  params: {
    location: location
    vmSize: vmSize
    adminPassword: adminPassword
  }
}

output resourceGroupName string = demoGroup.name
output privateEndpointStorageAccount string = lab.outputs.privateEndpointStorageAccount
