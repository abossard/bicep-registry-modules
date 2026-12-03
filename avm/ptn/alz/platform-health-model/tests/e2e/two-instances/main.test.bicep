targetScope = 'subscription'

metadata name = 'Two instances in the same resource group'
metadata description = 'This instance deploys the pattern twice into the same resource group with different candidate names, asserting disjoint derived model/identity names.'

// ========== //
// Parameters //
// ========== //

@description('Optional. The name of the resource group to deploy for testing purposes.')
@maxLength(90)
param resourceGroupName string = 'dep-${namePrefix}-alz.platform-health-model-${serviceShort}-rg'

@description('Optional. The location to deploy resources to.')
param resourceLocation string = deployment().location

@description('Optional. A short identifier for the kind of deployment. Should be kept short to not run into resource-name length-constraints.')
param serviceShort string = 'alzhmtwo'

@description('Optional. A token to inject into the name of each resource. This value can be automatically injected by the CI.')
param namePrefix string = '#_namePrefix_#'

// ============== //
// General resources
// ============== //

resource resourceGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: resourceGroupName
  location: resourceLocation
}

// ============== //
// Test Execution //
// ============== //

@batchSize(1)
module testDeployment '../../../main.bicep' = [
  for instanceIndex in [1, 2]: {
    name: '${uniqueString(deployment().name, resourceLocation)}-test-${serviceShort}-${instanceIndex}'
    scope: resourceGroup
    params: {
      name: '${namePrefix}${serviceShort}${instanceIndex}'
      location: resourceLocation
    }
  }
]
