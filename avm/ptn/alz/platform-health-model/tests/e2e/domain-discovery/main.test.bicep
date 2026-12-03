targetScope = 'subscription'

metadata name = 'Domain discovery matrix'
metadata description = 'One fixture per required domain behavior: security uses a case-variant duplicate subscription and the reviewed default resource types; identity shares a subscription with security (cross-domain Reader-scope dedup) with a narrow single-type override; connectivity has a mapped subscription but an explicit empty resource-type list (rule disabled); management has no mapped subscription at all (rule omitted).'

// ========== //
// Parameters //
// ========== //

@description('Optional. The name of the resource group to deploy for testing purposes.')
@maxLength(90)
param resourceGroupName string = 'dep-${namePrefix}-alz.platform-health-model-${serviceShort}-rg'

@description('Optional. The location to deploy resources to.')
param resourceLocation string = deployment().location

@description('Optional. A short identifier for the kind of deployment. Should be kept short to not run into resource-name length-constraints.')
param serviceShort string = 'alzhmdom'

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

module testDeployment '../../../main.bicep' = {
  name: '${uniqueString(deployment().name, resourceLocation)}-test-${serviceShort}'
  scope: resourceGroup
  params: {
    name: '${namePrefix}${serviceShort}'
    location: resourceLocation
    // Fake fixture subscription IDs: security and identity both map to the same subscription (in different
    // case, plus a duplicate within security itself), to exercise cross-domain and within-domain Reader-scope
    // dedup. Connectivity maps to a distinct subscription but explicitly empty types (rule disabled).
    // Management has no mapped subscription at all (rule omitted). Literal values only: the README example
    // extractor cannot parse test fixture parameters that use function calls.
    domains: {
      security: {
        subscriptionIds: [
          'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
          'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'
        ]
        // resourceTypes omitted: uses the reviewed domain default.
      }
      identity: {
        subscriptionIds: [
          'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
        ]
        resourceTypes: [
          'microsoft.keyvault/vaults'
        ]
      }
      connectivity: {
        subscriptionIds: [
          '22222222-2222-2222-2222-222222222222'
        ]
        resourceTypes: []
      }
      // management omitted entirely: no mapped subscription, no discovery rule.
    }
  }
}
