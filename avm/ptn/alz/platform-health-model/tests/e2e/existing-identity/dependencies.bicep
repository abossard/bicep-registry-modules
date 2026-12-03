@description('Optional. The location to deploy to.')
param location string = resourceGroup().location

@description('Required. The name of the existing user-assigned managed identity fixture.')
param uamiName string

resource uami 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: uamiName
  location: location
}

@description('The resource ID of the existing user-assigned managed identity fixture.')
output uamiResourceId string = uami.id
