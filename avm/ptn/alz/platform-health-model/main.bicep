metadata name = 'avm/ptn/alz/platform-health-model'
metadata description = '''This module deploys the Azure Landing Zones platform health model: one parent model, the four required domain models (security, identity, connectivity, management), and an optional Application Landing Zones aggregation model that only consumes existing application models.

DEV-ONLY: the generic Health Model resource module it references (`../../../res/cloud-health/healthmodel/main.bicep`) is not yet published. This relative source reference must be replaced with a published `br/public:avm/res/cloud-health/healthmodel:<version>` reference before this pattern itself is published, and release packaging must reject any reference to an unpublished/local sibling path.

Reader grants target only subscriptions with active domain discovery or enabled application aggregation. Parent discovery uses Reader on the model resource group unless an explicit subscription grant already covers it. No management-group, tenant-wide, or workspace grant is added.

Before deployment, inventory existing role assignments and deployment-stack ownership. Assignment names are scoped to this pattern instance, but that does not prove ownership or guarantee that Azure accepts another assignment for an existing principal/role/scope. Stop if an assignment collision or its ownership cannot be resolved. Never adopt a foreign grant or a shared identity into this deployment's ownership. Reviewed teardown must remove only owned resources and preserve shared identities, foreign grants, and unrelated resource-group contents.

Local snapshots evaluate configuration, not provider readiness. Discovery entity creation and nested health propagation remain unproved; do not deploy this draft until those cloud proof and ownership gates are satisfied.'''

@minLength(1)
@maxLength(30)
@description('Required. Candidate instance name. Derives disjoint child model/identity names; two instances in the same resource group must use different values.')
param name string

@description('Required. The explicit Health Model location. No fallback/default is provided; the caller must supply a supported region.')
param location string

@export()
@description('Discovery configuration for one health model domain.')
type healthModelDomainConfigType = {
  @description('Optional. Explicitly selected subscription IDs for this domain\'s discovery. Absent or empty omits the discovery rule.')
  subscriptionIds: string[]?

  @description('Optional. Resource-type override for this domain\'s discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set.')
  resourceTypes: string[]?
}

@export()
@description('Per-domain discovery configuration for the four required Health Model domains.')
type healthModelDomainsType = {
  @description('Optional. Discovery configuration for the security domain.')
  security: healthModelDomainConfigType?

  @description('Optional. Discovery configuration for the identity domain.')
  identity: healthModelDomainConfigType?

  @description('Optional. Discovery configuration for the connectivity domain.')
  connectivity: healthModelDomainConfigType?

  @description('Optional. Discovery configuration for the management domain.')
  management: healthModelDomainConfigType?
}

@description('Optional. Per-domain subscription/type discovery mapping for the four required domains. A domain absent here, or with no subscriptionIds, is still created as a model but with no discovery rule.')
param domains healthModelDomainsType = {}

@description('Optional. Enables the optional Application Landing Zones aggregation model. Off by default. Consumes existing application Health Models only; never authors application models or vends subscriptions.')
param enableApplicationAggregation bool = false

@description('Optional. Explicit application-model discovery subscription allowlist. Required (non-empty) when enableApplicationAggregation is true; ignored otherwise.')
param applicationSubscriptionIds string[]?

@description('Optional. Resource ID of an existing user-assigned managed identity to reference for discovery instead of creating one. Referenced as `existing`, never adopted as owned.')
param existingUserAssignedIdentityResourceId string?

import { lockType, roleAssignmentType, diagnosticSettingLogsOnlyType, managedIdentityAllType } from 'br/public:avm/utl/types/avm-common-types:0.7.0'

@description('Optional. Tags applied to every model created by this pattern.')
param tags object?

@description('Optional. The lock settings applied to every model created by this pattern.')
param lock lockType?

@description('Optional. Inbound role assignments applied uniformly to every model created by this pattern. Distinct from the outbound discovery Reader grants this pattern manages separately (see D3).')
param roleAssignments roleAssignmentType[]?

@description('Optional. Log-only diagnostic settings applied uniformly to every model created by this pattern.')
param diagnosticSettings diagnosticSettingLogsOnlyType[]?

@description('Optional. Enable/Disable usage telemetry for module.')
param enableTelemetry bool = true

import { authenticationSettingType, discoveryRuleType, entityType, relationshipType } from '../../../res/cloud-health/healthmodel/main.bicep'

// ============== //
// Variables      //
// ============== //

// Fixed, required topology. Order defines the domainModels module-array index used by the output block below.
var domainKeys = [
  'security'
  'identity'
  'connectivity'
  'management'
]

var parentDomainKeys = concat(domainKeys, enableApplicationAggregation ? ['applicationLandingZones'] : [])

var nameCharacters = 'abcdefghijklmnopqrstuvwxyz0123456789'
var invalidNameCharacters = filter(
  range(0, length(name)),
  index => !contains('${nameCharacters}-', toLower(substring(name, index, 1)))
)
var validatedName = contains('abcdefghijklmnopqrstuvwxyz', take(toLower(name), 1)) && contains(
    nameCharacters,
    toLower(last(name))
  ) && empty(invalidNameCharacters)
  ? name
  : fail('name must start with a letter, end with a letter or digit, and contain only letters, digits, or hyphens.')

// Reviewed PR167 domain defaults (head 3f672edf01cef5297adf4a5d03ed70d971280cbb), preserved verbatim.
// Applied only when a domain's `resourceTypes` is omitted; an explicit empty array still disables the rule.
var domainDefaultResourceTypes = {
  security: [
    'microsoft.keyvault/vaults'
    'microsoft.storage/storageaccounts'
    'microsoft.network/networksecuritygroups'
    'microsoft.operationalinsights/workspaces'
  ]
  identity: [
    'microsoft.keyvault/vaults'
    'microsoft.compute/virtualmachines'
    'microsoft.network/virtualnetworks'
    'microsoft.managedidentity/userassignedidentities'
  ]
  connectivity: [
    'microsoft.network/virtualnetworks'
    'microsoft.network/azurefirewalls'
    'microsoft.network/firewallpolicies'
    'microsoft.network/bastionhosts'
    'microsoft.network/virtualnetworkgateways'
    'microsoft.network/expressroutegateways'
    'microsoft.network/p2svpngateways'
    'microsoft.network/vpngateways'
    'microsoft.network/vpnserverconfigurations'
    'microsoft.network/virtualwans'
    'microsoft.network/virtualhubs'
    'microsoft.network/dnsresolvers'
    'microsoft.network/ddosprotectionplans'
    'microsoft.network/routetables'
    'microsoft.network/networksecuritygroups'
    'microsoft.network/publicipaddresses'
    'microsoft.network/privatednszones'
  ]
  management: [
    'microsoft.operationalinsights/workspaces'
    'microsoft.automation/automationaccounts'
    'microsoft.insights/datacollectionrules'
    'microsoft.managedidentity/userassignedidentities'
  ]
}

// Case-normalized, deduplicated helper. `union()` on two string arrays removes duplicates across both inputs,
// so folding a single (lower-cased) array against itself also removes the array's own internal duplicates.
func normalizeSubscriptionIds(subscriptionIds string[]) string[] => union(map(subscriptionIds, id => toLower(id)), [])

var effectiveDomains = toObject(domainKeys, domainKey => domainKey, domainKey => {
  subscriptionIds: normalizeSubscriptionIds(domains[?domainKey].?subscriptionIds ?? [])
  resourceTypes: domains[?domainKey].?resourceTypes ?? domainDefaultResourceTypes[domainKey]
})

func domainHasDiscoveryRule(effectiveDomain object) bool =>
  !empty(effectiveDomain.subscriptionIds) && !empty(effectiveDomain.resourceTypes)

var effectiveApplicationSubscriptionIds = normalizeSubscriptionIds(applicationSubscriptionIds ?? [])

// Least-privilege refinement (owner-approved 2026-09-24): explicit domain/application subscriptions get
// subscription-scoped Reader. The deployment/model subscription is deliberately NEVER folded into this
// explicit set - it gets a narrower resource-group-scoped Reader instead (see below), and only when it is
// not already covered by one of these explicit subscription-scope grants. No implicit management-group or
// tenant-wide grant is ever added either way.
var explicitReaderScopeSubscriptionIds = union(
  reduce(
    map(
      filter(domainKeys, domainKey => domainHasDiscoveryRule(effectiveDomains[domainKey])),
      domainKey => effectiveDomains[domainKey].subscriptionIds
    ),
    [],
    (current, next) => union(current, next)
  ),
  (enableApplicationAggregation ? effectiveApplicationSubscriptionIds : [])
)

var currentSubscriptionId = toLower(subscription().subscriptionId)
var currentSubscriptionAlreadyExplicit = contains(explicitReaderScopeSubscriptionIds, currentSubscriptionId)

// KQL builders. This pattern constructs subscription, type, and tag Azure Resource Graph queries.
// The resource module carries the native discovery specification type.
func quoteJoin(values string[]) string => join(map(values, value => '\'${value}\''), ', ')

func buildResourceDiscoveryQuery(subscriptionIdsForQuery string[], resourceTypesForQuery string[]) string =>
  'Resources | where subscriptionId in (${quoteJoin(subscriptionIdsForQuery)}) | where type in~ (${quoteJoin(resourceTypesForQuery)})'

// One rule per domain key (discover-domain-<key>), each bounded to this deployment's own subscription/
// resource group and filtered to that single domain, so the parent's authored entity-domain-<key> grouping
// entity can bind to its own discovery-returned entity (never a combined, unfiltered rule).
func buildSingleDomainModelDiscoveryQuery(
  subscriptionId string,
  resourceGroupName string,
  instanceName string,
  domainKey string
) string =>
  domainKey == 'applicationLandingZones'
    ? 'Resources | where type =~ \'microsoft.cloudhealth/healthmodels\' | where subscriptionId =~ \'${subscriptionId}\' and resourceGroup =~ \'${resourceGroupName}\' | where tags[\'alzHealthModelRole\'] =~ \'application-aggregation\' and tags[\'alzHealthModelParent\'] =~ \'${instanceName}\''
    : 'Resources | where type =~ \'microsoft.cloudhealth/healthmodels\' | where subscriptionId =~ \'${subscriptionId}\' and resourceGroup =~ \'${resourceGroupName}\' | where tags[\'alzHealthModelRole\'] =~ \'domain\' and tags[\'alzHealthModelParent\'] =~ \'${instanceName}\' and tags[\'alzHealthModelDomain\'] =~ \'${domainKey}\''

// Existing application models only: same resource type, restricted to the explicit allowlist, excluding any
// resource already tagged as belonging to this pattern (its own parent/domain/aggregation models).
func buildApplicationModelDiscoveryQuery(subscriptionIdsForQuery string[]) string =>
  'Resources | where type =~ \'microsoft.cloudhealth/healthmodels\' | where subscriptionId in (${quoteJoin(subscriptionIdsForQuery)}) | where isnull(tags[\'alzHealthModelRole\'])'

var commonTags = tags ?? {}
var parentModelTags = union(commonTags, { alzHealthModelRole: 'parent', alzHealthModelParent: name })
var applicationModelTags = union(
  commonTags,
  { alzHealthModelRole: 'application-aggregation', alzHealthModelParent: name }
)

func buildDomainModelTags(baseTags object, instanceName string, domainKey string) object =>
  union(baseTags, { alzHealthModelRole: 'domain', alzHealthModelParent: instanceName, alzHealthModelDomain: domainKey })

// ============== //
// Discovery identity (D3): create/reuse one UAMI, then grant scoped Reader, before any model deployment.
// ============== //

#disable-next-line no-deployments-resources
resource avmTelemetry 'Microsoft.Resources/deployments@2024-07-01' = if (enableTelemetry) {
  name: '46d3xbcp.ptn.alz-platform-health-model.${replace('-..--..-', '.', '-')}.${substring(uniqueString(deployment().name, location), 0, 4)}'
  properties: {
    mode: 'Incremental'
    template: {
      '$schema': 'https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#'
      contentVersion: '1.0.0.0'
      resources: []
      outputs: {
        telemetry: {
          type: 'String'
          value: 'For more information, see https://aka.ms/avm/TelemetryInfo'
        }
      }
    }
  }
}

var isExistingIdentity = existingUserAssignedIdentityResourceId != null

resource existingDiscoveryIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = if (isExistingIdentity) {
  name: last(split(existingUserAssignedIdentityResourceId!, '/'))
  scope: resourceGroup(
    split(existingUserAssignedIdentityResourceId!, '/')[2],
    split(existingUserAssignedIdentityResourceId!, '/')[4]
  )
}

module newDiscoveryIdentity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = if (!isExistingIdentity) {
  name: '${uniqueString(deployment().name, location)}-discovery-identity'
  params: {
    name: '${validatedName}-discovery-id'
    location: location
    tags: commonTags
    enableTelemetry: enableTelemetry
  }
}

var discoveryIdentityResourceId = isExistingIdentity
  ? existingUserAssignedIdentityResourceId!
  : newDiscoveryIdentity!.outputs.resourceId
var discoveryIdentityPrincipalId = isExistingIdentity
  ? existingDiscoveryIdentity!.properties.principalId
  : newDiscoveryIdentity!.outputs.principalId

var discoveryManagedIdentity managedIdentityAllType = {
  userAssignedResourceIds: [discoveryIdentityResourceId]
}

var discoveryAuthenticationSettings authenticationSettingType[] = [
  {
    name: 'discovery'
    managedIdentityName: discoveryIdentityResourceId
  }
]

module readerRoleAssignment 'br/public:avm/res/authorization/role-assignment/sub-scope:0.1.1' = [
  for scopeSubscriptionId in explicitReaderScopeSubscriptionIds: {
    name: '${uniqueString(deployment().name, location, scopeSubscriptionId)}-reader'
    scope: subscription(scopeSubscriptionId)
    params: {
      name: guid(
        resourceGroup().id,
        name,
        scopeSubscriptionId,
        discoveryIdentityPrincipalId,
        'acdd72a7-3385-48ef-bd42-f606fba81ae7'
      )
      principalId: discoveryIdentityPrincipalId
      roleDefinitionIdOrName: 'Reader'
      principalType: 'ServicePrincipal'
      description: 'ALZ platform Health Model (${name}) discovery Reader, managed by avm/ptn/alz/platform-health-model.'
      enableTelemetry: enableTelemetry
    }
  }
]

// Narrower resource-group-scoped Reader for the parent's own same-subscription/RG ARG discovery of domain
// models (see buildSingleDomainModelDiscoveryQuery), granted only when the deployment subscription is not
// already covered by one of the explicit subscription-scope grants above (avoids a redundant broader grant
// when the deployment subscription happens to coincide with a mapped domain/application scope). Verified
// published pin avm/res/authorization/role-assignment/rg-scope:0.1.1; it has no explicit targetScope
// (implicit resourceGroup), so it deploys into this pattern's own resource group without a scope override.
module readerRoleAssignmentRg 'br/public:avm/res/authorization/role-assignment/rg-scope:0.1.1' = if (!currentSubscriptionAlreadyExplicit) {
  name: '${uniqueString(deployment().name, location)}-reader-rg'
  params: {
    name: guid(resourceGroup().id, name, discoveryIdentityPrincipalId, 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
    principalId: discoveryIdentityPrincipalId
    roleDefinitionIdOrName: 'Reader'
    principalType: 'ServicePrincipal'
    description: 'ALZ platform Health Model (${name}) discovery Reader for the parent\'s same-resource-group domain-model ARG query, managed by avm/ptn/alz/platform-health-model.'
    enableTelemetry: enableTelemetry
  }
}

// ============== //
// Domain models (D1): always created; discovery rule only when a subscription and a non-empty type list are
// both resolved (D4: recommended signals enabled, Resource Health disabled, discoverRelationships enabled).
// ============== //

func buildDomainDiscoveryRules(effectiveDomain object) discoveryRuleType[] =>
  domainHasDiscoveryRule(effectiveDomain)
    ? [
        {
          name: 'discovery'
          authenticationSettingName: 'discovery'
          specification: {
            kind: 'ResourceGraphQuery'
            resourceGraphQuery: buildResourceDiscoveryQuery(
              effectiveDomain.subscriptionIds,
              effectiveDomain.resourceTypes
            )
          }
          addRecommendedSignals: 'Enabled'
          addResourceHealthSignal: 'Disabled'
          discoverRelationships: 'Enabled'
        }
      ]
    : []

// Authored source rollup connection: the domain model's implicit root entity (the provider names it after the
// model itself) direct-selects the discovery-returned entity for its own single discovery rule. Never a
// predeclared/guessed entity - the generic module resolves childDiscoveryRuleName to the rule's actual
// provider-returned entity. Omitted entirely when the domain has no active discovery rule.
func buildDomainRelationships(effectiveDomain object, domainModelName string) relationshipType[] =>
  domainHasDiscoveryRule(effectiveDomain)
    ? [
        {
          name: 'root-to-discovery'
          parentEntityName: domainModelName
          childType: 'DiscoveryRule'
          childDiscoveryRuleName: 'discovery'
        }
      ]
    : []

module domainModel '../../../res/cloud-health/healthmodel/main.bicep' = [
  for domainKey in domainKeys: {
    name: '${uniqueString(deployment().name, location, domainKey)}-domain'
    params: {
      name: '${validatedName}-${domainKey}'
      location: location
      tags: buildDomainModelTags(commonTags, name, domainKey)
      managedIdentities: domainHasDiscoveryRule(effectiveDomains[domainKey]) ? discoveryManagedIdentity : null
      lock: lock
      roleAssignments: roleAssignments
      diagnosticSettings: diagnosticSettings
      enableTelemetry: enableTelemetry
      authenticationSettings: domainHasDiscoveryRule(effectiveDomains[domainKey])
        ? discoveryAuthenticationSettings
        : null
      discoveryRules: buildDomainDiscoveryRules(effectiveDomains[domainKey])
      relationships: buildDomainRelationships(effectiveDomains[domainKey], '${name}-${domainKey}')
    }
    dependsOn: [readerRoleAssignment, readerRoleAssignmentRg]
  }
]

// ============== //
// Parent model (D1/D4): discovers each sibling domain model with its own domain-key-filtered rule, bounded to
// this deployment's own subscription/resource group. Authors one entity-domain-<key> grouping entity per
// domain (Standard impact, WorstOf dependency aggregation) and binds it to its own discovery rule's
// provider-returned entity - never a combined rule or a guessed rule-name endpoint. All discovery toggles
// disabled; this is topology discovery, not evaluation.
// ============== //

var parentDiscoveryRules discoveryRuleType[] = [
  for domainKey in parentDomainKeys: {
    name: 'discover-domain-${domainKey}'
    authenticationSettingName: 'discovery'
    specification: {
      kind: 'ResourceGraphQuery'
      resourceGraphQuery: buildSingleDomainModelDiscoveryQuery(
        subscription().subscriptionId,
        resourceGroup().name,
        name,
        domainKey
      )
    }
    addRecommendedSignals: 'Disabled'
    addResourceHealthSignal: 'Disabled'
    discoverRelationships: 'Disabled'
  }
]

var parentEntities entityType[] = [
  for domainKey in parentDomainKeys: {
    name: 'entity-domain-${domainKey}'
    displayName: 'Domain: ${domainKey}'
    impact: 'Standard'
    signalGroups: {
      dependencies: {
        aggregationType: 'WorstOf'
        ignoreUnknown: false
      }
    }
  }
]

var parentRootToEntityRelationships relationshipType[] = [
  for domainKey in parentDomainKeys: {
    name: 'root-to-entity-domain-${domainKey}'
    parentEntityName: '${name}-parent'
    childType: 'Entity'
    childEntityName: 'entity-domain-${domainKey}'
  }
]

var parentEntityToDiscoveryRelationships relationshipType[] = [
  for domainKey in parentDomainKeys: {
    name: 'entity-domain-${domainKey}-to-discover-domain-${domainKey}'
    parentEntityName: 'entity-domain-${domainKey}'
    childType: 'DiscoveryRule'
    childDiscoveryRuleName: 'discover-domain-${domainKey}'
  }
]

var parentRelationships relationshipType[] = concat(
  parentRootToEntityRelationships,
  parentEntityToDiscoveryRelationships
)

module parentModel '../../../res/cloud-health/healthmodel/main.bicep' = {
  name: '${uniqueString(deployment().name, location)}-parent'
  params: {
    name: '${validatedName}-parent'
    location: location
    tags: parentModelTags
    managedIdentities: discoveryManagedIdentity
    lock: lock
    roleAssignments: roleAssignments
    diagnosticSettings: diagnosticSettings
    enableTelemetry: enableTelemetry
    authenticationSettings: discoveryAuthenticationSettings
    discoveryRules: parentDiscoveryRules
    entities: parentEntities
    relationships: parentRelationships
  }
  dependsOn: [readerRoleAssignment, readerRoleAssignmentRg]
}

// ============== //
// Optional Application Landing Zones aggregation (D1): consumes existing application models only, never
// authors application models or vends subscriptions. Requires an explicit non-empty subscription allowlist.
// ============== //

var applicationAggregationDiscoveryRules discoveryRuleType[] = [
  {
    name: 'discovery'
    authenticationSettingName: 'discovery'
    specification: {
      kind: 'ResourceGraphQuery'
      resourceGraphQuery: enableApplicationAggregation && empty(effectiveApplicationSubscriptionIds)
        ? fail('enableApplicationAggregation is true but applicationSubscriptionIds is empty. An explicit non-empty subscription allowlist is required.')
        : buildApplicationModelDiscoveryQuery(effectiveApplicationSubscriptionIds)
    }
    addRecommendedSignals: 'Disabled'
    addResourceHealthSignal: 'Disabled'
    discoverRelationships: 'Disabled'
  }
]

// Authored source rollup connection: the aggregation model's implicit root direct-selects the discovery rule's
// provider-returned entity, mirroring the domain models' binding (never a guessed rule-name endpoint).
var applicationAggregationRelationships relationshipType[] = [
  {
    name: 'root-to-discovery'
    parentEntityName: '${name}-appzones'
    childType: 'DiscoveryRule'
    childDiscoveryRuleName: 'discovery'
  }
]

module applicationAggregationModel '../../../res/cloud-health/healthmodel/main.bicep' = if (enableApplicationAggregation) {
  name: '${uniqueString(deployment().name, location)}-app'
  params: {
    name: '${validatedName}-appzones'
    location: location
    tags: applicationModelTags
    managedIdentities: discoveryManagedIdentity
    lock: lock
    roleAssignments: roleAssignments
    diagnosticSettings: diagnosticSettings
    enableTelemetry: enableTelemetry
    authenticationSettings: discoveryAuthenticationSettings
    discoveryRules: applicationAggregationDiscoveryRules
    relationships: applicationAggregationRelationships
  }
  dependsOn: [readerRoleAssignment, readerRoleAssignmentRg]
}

// ============ //
// Outputs      //
// ============ //

@export()
@description('Resource IDs of the four required domain models, keyed by domain, plus the optional Application Landing Zones aggregation model.')
type domainResourceIdsType = {
  @description('The resource ID of the security domain Health Model.')
  security: string

  @description('The resource ID of the identity domain Health Model.')
  identity: string

  @description('The resource ID of the connectivity domain Health Model.')
  connectivity: string

  @description('The resource ID of the management domain Health Model.')
  management: string

  @description('The resource ID of the Application Landing Zones aggregation model. Omitted unless enableApplicationAggregation is true.')
  applicationLandingZones: string?
}

@description('The resource ID of the parent Health Model.')
output parentResourceId string = parentModel.outputs.resourceId

@description('The resource IDs of the four required domain models, keyed by domain, plus the optional Application Landing Zones aggregation model.')
output domainResourceIds domainResourceIdsType = union(
  {
    security: resourceId('Microsoft.CloudHealth/healthmodels', '${validatedName}-security')
    identity: resourceId('Microsoft.CloudHealth/healthmodels', '${validatedName}-identity')
    connectivity: resourceId('Microsoft.CloudHealth/healthmodels', '${validatedName}-connectivity')
    management: resourceId('Microsoft.CloudHealth/healthmodels', '${validatedName}-management')
  },
  enableApplicationAggregation
    ? { applicationLandingZones: resourceId('Microsoft.CloudHealth/healthmodels', '${validatedName}-appzones') }
    : {}
)

@description('The resource ID of the discovery user-assigned managed identity (existing or newly created).')
output discoveryIdentityResourceId string = discoveryIdentityResourceId

@description('The principal ID of the discovery user-assigned managed identity.')
output discoveryIdentityPrincipalId string = discoveryIdentityPrincipalId

@description('The name of the resource group the models were deployed into.')
output resourceGroupName string = resourceGroup().name
