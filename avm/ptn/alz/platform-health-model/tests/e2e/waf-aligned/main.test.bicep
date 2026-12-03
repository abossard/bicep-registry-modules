targetScope = 'subscription'

metadata name = 'WAF-aligned'
metadata description = 'This instance deploys the module in alignment with the best-practices of the Azure Well-Architected Framework: a lock, inbound role assignment, log-only diagnostic settings, tags, all four domains mapped to real subscriptions, and the optional Application Landing Zones aggregation enabled.'

// ========== //
// Parameters //
// ========== //

@description('Optional. The name of the resource group to deploy for testing purposes.')
@maxLength(90)
param resourceGroupName string = 'dep-${namePrefix}-alz.platform-health-model-${serviceShort}-rg'

@description('Optional. The location to deploy resources to.')
param resourceLocation string = deployment().location

@description('Optional. A short identifier for the kind of deployment. Should be kept short to not run into resource-name length-constraints.')
param serviceShort string = 'alzhmwaf'

@description('Optional. A token to inject into the name of each resource. This value can be automatically injected by the CI.')
param namePrefix string = '#_namePrefix_#'

// ============ //
// Dependencies //
// ============ //

module dependencies './dependencies.bicep' = {
  name: '${uniqueString(deployment().name, resourceLocation)}-test-dependencies'
  scope: resourceGroup
  params: {
    lawName: 'dep${namePrefix}law${serviceShort}'
  }
}

// General resources
// =================
resource resourceGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: resourceGroupName
  location: resourceLocation
}

// ============== //
// Test Execution //
// ============== //

module testDeployment '../../../main.bicep' = {
  scope: resourceGroup
  name: '${uniqueString(deployment().name, resourceLocation)}-test-${serviceShort}'
  params: {
    name: '${namePrefix}${serviceShort}'
    location: resourceLocation
    tags: {
      Environment: 'Non-Prod'
      'hidden-title': 'This is visible in the resource name'
      Role: 'DeploymentValidation'
    }
    lock: {
      kind: 'CanNotDelete'
      name: 'myCustomLockName'
    }
    roleAssignments: [
      {
        principalId: '11111111-1111-1111-1111-111111111111'
        roleDefinitionIdOrName: 'Reader'
        principalType: 'ServicePrincipal'
      }
    ]
    diagnosticSettings: [
      {
        workspaceResourceId: dependencies.outputs.logAnalyticsResourceId
      }
    ]
    domains: {
      security: {
        subscriptionIds: [
          '33333333-3333-3333-3333-333333333333'
        ]
      }
      identity: {
        subscriptionIds: [
          '33333333-3333-3333-3333-333333333333'
        ]
      }
      connectivity: {
        subscriptionIds: [
          '44444444-4444-4444-4444-444444444444'
        ]
      }
      management: {
        subscriptionIds: [
          '44444444-4444-4444-4444-444444444444'
        ]
      }
    }
    enableApplicationAggregation: true
    applicationSubscriptionIds: [
      '55555555-5555-5555-5555-555555555555'
    ]
  }
}
