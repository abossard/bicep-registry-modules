# avm/ptn/alz/platform-health-model `[Alz/PlatformHealthModel]`

This module deploys the Azure Landing Zones platform health model: one parent model, the four required domain models (security, identity, connectivity, management), and an optional Application Landing Zones aggregation model that only consumes existing application models.

DEV-ONLY: the generic Health Model resource module it references (`../../../res/cloud-health/healthmodel/main.bicep`) is not yet published. This relative source reference must be replaced with a published `br/public:avm/res/cloud-health/healthmodel:<version>` reference before this pattern itself is published, and release packaging must reject any reference to an unpublished/local sibling path.

Reader grants target only subscriptions with active domain discovery or enabled application aggregation. Parent discovery uses Reader on the model resource group unless an explicit subscription grant already covers it. No management-group, tenant-wide, or workspace grant is added.

Before deployment, inventory existing role assignments and deployment-stack ownership. Assignment names are scoped to this pattern instance, but that does not prove ownership or guarantee that Azure accepts another assignment for an existing principal/role/scope. Stop if an assignment collision or its ownership cannot be resolved. Never adopt a foreign grant or a shared identity into this deployment's ownership. Reviewed teardown must remove only owned resources and preserve shared identities, foreign grants, and unrelated resource-group contents.

Local snapshots evaluate configuration, not provider readiness. Discovery entity creation and nested health propagation remain unproved; do not deploy this draft until those cloud proof and ownership gates are satisfied.

You can reference the module as follows:
```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: { (...) }
}
```
For examples, please refer to the [Usage Examples](#usage-examples) section.

## Navigation

- [Resource Types](#Resource-Types)
- [Usage examples](#Usage-examples)
- [Parameters](#Parameters)
- [Outputs](#Outputs)
- [Cross-referenced modules](#Cross-referenced-modules)
- [Data Collection](#Data-Collection)

## Resource Types

| Resource Type | API Version | References |
| :-- | :-- | :-- |
| `Microsoft.Authorization/locks` | 2020-05-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.authorization_locks.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.Authorization/2020-05-01/locks)</li></ul> |
| `Microsoft.Authorization/roleAssignments` | 2022-04-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.authorization_roleassignments.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.Authorization/2022-04-01/roleAssignments)</li></ul> |
| `Microsoft.CloudHealth/healthmodels` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels)</li></ul> |
| `Microsoft.CloudHealth/healthmodels/authenticationsettings` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels_authenticationsettings.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels/authenticationsettings)</li></ul> |
| `Microsoft.CloudHealth/healthmodels/discoveryrules` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels_discoveryrules.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels/discoveryrules)</li></ul> |
| `Microsoft.CloudHealth/healthmodels/entities` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels_entities.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels/entities)</li></ul> |
| `Microsoft.CloudHealth/healthmodels/relationships` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels_relationships.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels/relationships)</li></ul> |
| `Microsoft.CloudHealth/healthmodels/signaldefinitions` | 2026-11-01 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.cloudhealth_healthmodels_signaldefinitions.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.CloudHealth/2026-11-01/healthmodels/signaldefinitions)</li></ul> |
| `Microsoft.Insights/diagnosticSettings` | 2021-05-01-preview | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.insights_diagnosticsettings.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.Insights/2021-05-01-preview/diagnosticSettings)</li></ul> |
| `Microsoft.ManagedIdentity/userAssignedIdentities` | 2024-11-30 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.managedidentity_userassignedidentities.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.ManagedIdentity/2024-11-30/userAssignedIdentities)</li></ul> |
| `Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials` | 2024-11-30 | <ul style="padding-left: 0px;"><li>[AzAdvertizer](https://www.azadvertizer.net/azresourcetypes/microsoft.managedidentity_userassignedidentities_federatedidentitycredentials.html)</li><li>[Template reference](https://learn.microsoft.com/en-us/azure/templates/Microsoft.ManagedIdentity/2024-11-30/userAssignedIdentities/federatedIdentityCredentials)</li></ul> |

## Usage examples

The following section provides usage examples for the module, which were used to validate and deploy the module successfully. For a full reference, please review the module's test folder in its repository.

>**Note**: Each example lists all the required parameters first, followed by the rest - each in alphabetical order.

>**Note**: To reference the module, please use the following syntax `br/public:avm/ptn/alz/platform-health-model:<version>`.

- [Application Landing Zones aggregation enabled](#example-1-application-landing-zones-aggregation-enabled)
- [Using only defaults](#example-2-using-only-defaults)
- [Domain discovery matrix](#example-3-domain-discovery-matrix)
- [Existing discovery identity](#example-4-existing-discovery-identity)
- [Two instances in the same resource group](#example-5-two-instances-in-the-same-resource-group)
- [WAF-aligned](#example-6-waf-aligned)

### Example 1: _Application Landing Zones aggregation enabled_

This instance enables the optional Application Landing Zones aggregation model with an explicit subscription allowlist, and asserts the fifth model and its output key appear only in this case.

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/app-aggregation]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: 'alzhmapp'
    // Non-required parameters
    applicationSubscriptionIds: [
      '11111111-1111-1111-1111-111111111111'
    ]
    enableApplicationAggregation: true
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "alzhmapp"
    },
    // Non-required parameters
    "applicationSubscriptionIds": {
      "value": [
        "11111111-1111-1111-1111-111111111111"
      ]
    },
    "enableApplicationAggregation": {
      "value": true
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = 'alzhmapp'
// Non-required parameters
param applicationSubscriptionIds = [
  '11111111-1111-1111-1111-111111111111'
]
param enableApplicationAggregation = true
```

</details>
<p>

### Example 2: _Using only defaults_

This instance deploys the module with the minimum set of required parameters: one parent, the four required domain models, no application aggregation, and a newly created discovery identity.

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/defaults]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: 'alzhmmin'
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "alzhmmin"
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = 'alzhmmin'
```

</details>
<p>

### Example 3: _Domain discovery matrix_

One fixture per required domain behavior: security uses a case-variant duplicate subscription and the reviewed default resource types; identity shares a subscription with security (cross-domain Reader-scope dedup) with a narrow single-type override; connectivity has a mapped subscription but an explicit empty resource-type list (rule disabled); management has no mapped subscription at all (rule omitted).

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/domain-discovery]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: 'alzhmdom'
    // Non-required parameters
    domains: {
      connectivity: {
        resourceTypes: []
        subscriptionIds: [
          '22222222-2222-2222-2222-222222222222'
        ]
      }
      identity: {
        resourceTypes: [
          'microsoft.keyvault/vaults'
        ]
        subscriptionIds: [
          'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
        ]
      }
      security: {
        subscriptionIds: [
          'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
          'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'
        ]
      }
    }
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "alzhmdom"
    },
    // Non-required parameters
    "domains": {
      "value": {
        "connectivity": {
          "resourceTypes": [],
          "subscriptionIds": [
            "22222222-2222-2222-2222-222222222222"
          ]
        },
        "identity": {
          "resourceTypes": [
            "microsoft.keyvault/vaults"
          ],
          "subscriptionIds": [
            "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
          ]
        },
        "security": {
          "subscriptionIds": [
            "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
            "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"
          ]
        }
      }
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = 'alzhmdom'
// Non-required parameters
param domains = {
  connectivity: {
    resourceTypes: []
    subscriptionIds: [
      '22222222-2222-2222-2222-222222222222'
    ]
  }
  identity: {
    resourceTypes: [
      'microsoft.keyvault/vaults'
    ]
    subscriptionIds: [
      'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
    ]
  }
  security: {
    subscriptionIds: [
      'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
      'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'
    ]
  }
}
```

</details>
<p>

### Example 4: _Existing discovery identity_

This instance references a pre-existing user-assigned managed identity instead of creating one, asserting no new identity resource is authored and the existing identity is only read, never adopted.

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/existing-identity]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: 'alzhmid'
    // Non-required parameters
    existingUserAssignedIdentityResourceId: '<existingUserAssignedIdentityResourceId>'
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "alzhmid"
    },
    // Non-required parameters
    "existingUserAssignedIdentityResourceId": {
      "value": "<existingUserAssignedIdentityResourceId>"
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = 'alzhmid'
// Non-required parameters
param existingUserAssignedIdentityResourceId = '<existingUserAssignedIdentityResourceId>'
```

</details>
<p>

### Example 5: _Two instances in the same resource group_

This instance deploys the pattern twice into the same resource group with different candidate names, asserting disjoint derived model/identity names.

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/two-instances]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: '<name>'
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "<name>"
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = '<name>'
```

</details>
<p>

### Example 6: _WAF-aligned_

This instance deploys the module in alignment with the best-practices of the Azure Well-Architected Framework: a lock, inbound role assignment, log-only diagnostic settings, tags, all four domains mapped to real subscriptions, and the optional Application Landing Zones aggregation enabled.

You can find the full example and the setup of its dependencies in the deployment test folder path [/tests/e2e/waf-aligned]


<details>

<summary>via Bicep module</summary>

```bicep
module platformHealthModel 'br/public:avm/ptn/alz/platform-health-model:<version>' = {
  params: {
    // Required parameters
    location: '<location>'
    name: 'alzhmwaf'
    // Non-required parameters
    applicationSubscriptionIds: [
      '55555555-5555-5555-5555-555555555555'
    ]
    diagnosticSettings: [
      {
        workspaceResourceId: '<workspaceResourceId>'
      }
    ]
    domains: {
      connectivity: {
        subscriptionIds: [
          '44444444-4444-4444-4444-444444444444'
        ]
      }
      identity: {
        subscriptionIds: [
          '33333333-3333-3333-3333-333333333333'
        ]
      }
      management: {
        subscriptionIds: [
          '44444444-4444-4444-4444-444444444444'
        ]
      }
      security: {
        subscriptionIds: [
          '33333333-3333-3333-3333-333333333333'
        ]
      }
    }
    enableApplicationAggregation: true
    lock: {
      kind: 'CanNotDelete'
      name: 'myCustomLockName'
    }
    roleAssignments: [
      {
        principalId: '11111111-1111-1111-1111-111111111111'
        principalType: 'ServicePrincipal'
        roleDefinitionIdOrName: 'Reader'
      }
    ]
    tags: {
      Environment: 'Non-Prod'
      'hidden-title': 'This is visible in the resource name'
      Role: 'DeploymentValidation'
    }
  }
}
```

</details>
<p>

<details>

<summary>via JSON parameters file</summary>

```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    // Required parameters
    "location": {
      "value": "<location>"
    },
    "name": {
      "value": "alzhmwaf"
    },
    // Non-required parameters
    "applicationSubscriptionIds": {
      "value": [
        "55555555-5555-5555-5555-555555555555"
      ]
    },
    "diagnosticSettings": {
      "value": [
        {
          "workspaceResourceId": "<workspaceResourceId>"
        }
      ]
    },
    "domains": {
      "value": {
        "connectivity": {
          "subscriptionIds": [
            "44444444-4444-4444-4444-444444444444"
          ]
        },
        "identity": {
          "subscriptionIds": [
            "33333333-3333-3333-3333-333333333333"
          ]
        },
        "management": {
          "subscriptionIds": [
            "44444444-4444-4444-4444-444444444444"
          ]
        },
        "security": {
          "subscriptionIds": [
            "33333333-3333-3333-3333-333333333333"
          ]
        }
      }
    },
    "enableApplicationAggregation": {
      "value": true
    },
    "lock": {
      "value": {
        "kind": "CanNotDelete",
        "name": "myCustomLockName"
      }
    },
    "roleAssignments": {
      "value": [
        {
          "principalId": "11111111-1111-1111-1111-111111111111",
          "principalType": "ServicePrincipal",
          "roleDefinitionIdOrName": "Reader"
        }
      ]
    },
    "tags": {
      "value": {
        "Environment": "Non-Prod",
        "hidden-title": "This is visible in the resource name",
        "Role": "DeploymentValidation"
      }
    }
  }
}
```

</details>
<p>

<details>

<summary>via Bicep parameters file</summary>

```bicep-params
using 'br/public:avm/ptn/alz/platform-health-model:<version>'

// Required parameters
param location = '<location>'
param name = 'alzhmwaf'
// Non-required parameters
param applicationSubscriptionIds = [
  '55555555-5555-5555-5555-555555555555'
]
param diagnosticSettings = [
  {
    workspaceResourceId: '<workspaceResourceId>'
  }
]
param domains = {
  connectivity: {
    subscriptionIds: [
      '44444444-4444-4444-4444-444444444444'
    ]
  }
  identity: {
    subscriptionIds: [
      '33333333-3333-3333-3333-333333333333'
    ]
  }
  management: {
    subscriptionIds: [
      '44444444-4444-4444-4444-444444444444'
    ]
  }
  security: {
    subscriptionIds: [
      '33333333-3333-3333-3333-333333333333'
    ]
  }
}
param enableApplicationAggregation = true
param lock = {
  kind: 'CanNotDelete'
  name: 'myCustomLockName'
}
param roleAssignments = [
  {
    principalId: '11111111-1111-1111-1111-111111111111'
    principalType: 'ServicePrincipal'
    roleDefinitionIdOrName: 'Reader'
  }
]
param tags = {
  Environment: 'Non-Prod'
  'hidden-title': 'This is visible in the resource name'
  Role: 'DeploymentValidation'
}
```

</details>
<p>

## Parameters

**Required parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`location`](#parameter-location) | string | The explicit Health Model location. No fallback/default is provided; the caller must supply a supported region. |
| [`name`](#parameter-name) | string | Candidate instance name. Derives disjoint child model/identity names; two instances in the same resource group must use different values. |

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`applicationSubscriptionIds`](#parameter-applicationsubscriptionids) | array | Explicit application-model discovery subscription allowlist. Required (non-empty) when enableApplicationAggregation is true; ignored otherwise. |
| [`diagnosticSettings`](#parameter-diagnosticsettings) | array | Log-only diagnostic settings applied uniformly to every model created by this pattern. |
| [`domains`](#parameter-domains) | object | Per-domain subscription/type discovery mapping for the four required domains. A domain absent here, or with no subscriptionIds, is still created as a model but with no discovery rule. |
| [`enableApplicationAggregation`](#parameter-enableapplicationaggregation) | bool | Enables the optional Application Landing Zones aggregation model. Off by default. Consumes existing application Health Models only; never authors application models or vends subscriptions. |
| [`enableTelemetry`](#parameter-enabletelemetry) | bool | Enable/Disable usage telemetry for module. |
| [`existingUserAssignedIdentityResourceId`](#parameter-existinguserassignedidentityresourceid) | string | Resource ID of an existing user-assigned managed identity to reference for discovery instead of creating one. Referenced as `existing`, never adopted as owned. |
| [`lock`](#parameter-lock) | object | The lock settings applied to every model created by this pattern. |
| [`roleAssignments`](#parameter-roleassignments) | array | Inbound role assignments applied uniformly to every model created by this pattern. Distinct from the outbound discovery Reader grants this pattern manages separately (see D3). |
| [`tags`](#parameter-tags) | object | Tags applied to every model created by this pattern. |

### Parameter: `location`

The explicit Health Model location. No fallback/default is provided; the caller must supply a supported region.

- Required: Yes
- Type: string

### Parameter: `name`

Candidate instance name. Derives disjoint child model/identity names; two instances in the same resource group must use different values.

- Required: Yes
- Type: string

### Parameter: `applicationSubscriptionIds`

Explicit application-model discovery subscription allowlist. Required (non-empty) when enableApplicationAggregation is true; ignored otherwise.

- Required: No
- Type: array

### Parameter: `diagnosticSettings`

Log-only diagnostic settings applied uniformly to every model created by this pattern.

- Required: No
- Type: array

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`eventHubAuthorizationRuleResourceId`](#parameter-diagnosticsettingseventhubauthorizationruleresourceid) | string | Resource ID of the diagnostic event hub authorization rule for the Event Hubs namespace in which the event hub should be created or streamed to. |
| [`eventHubName`](#parameter-diagnosticsettingseventhubname) | string | Name of the diagnostic event hub within the namespace to which logs are streamed. Without this, an event hub is created for each log category. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub. |
| [`logAnalyticsDestinationType`](#parameter-diagnosticsettingsloganalyticsdestinationtype) | string | A string indicating whether the export to Log Analytics should use the default destination type, i.e. AzureDiagnostics, or use a destination type. |
| [`logCategoriesAndGroups`](#parameter-diagnosticsettingslogcategoriesandgroups) | array | The name of logs that will be streamed. "allLogs" includes all possible logs for the resource. Set to `[]` to disable log collection. |
| [`marketplacePartnerResourceId`](#parameter-diagnosticsettingsmarketplacepartnerresourceid) | string | The full ARM resource ID of the Marketplace resource to which you would like to send Diagnostic Logs. |
| [`name`](#parameter-diagnosticsettingsname) | string | The name of diagnostic setting. |
| [`storageAccountResourceId`](#parameter-diagnosticsettingsstorageaccountresourceid) | string | Resource ID of the diagnostic storage account. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub. |
| [`workspaceResourceId`](#parameter-diagnosticsettingsworkspaceresourceid) | string | Resource ID of the diagnostic log analytics workspace. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub. |

### Parameter: `diagnosticSettings.eventHubAuthorizationRuleResourceId`

Resource ID of the diagnostic event hub authorization rule for the Event Hubs namespace in which the event hub should be created or streamed to.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.eventHubName`

Name of the diagnostic event hub within the namespace to which logs are streamed. Without this, an event hub is created for each log category. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.logAnalyticsDestinationType`

A string indicating whether the export to Log Analytics should use the default destination type, i.e. AzureDiagnostics, or use a destination type.

- Required: No
- Type: string
- Allowed:
  ```Bicep
  [
    'AzureDiagnostics'
    'Dedicated'
  ]
  ```

### Parameter: `diagnosticSettings.logCategoriesAndGroups`

The name of logs that will be streamed. "allLogs" includes all possible logs for the resource. Set to `[]` to disable log collection.

- Required: No
- Type: array

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`category`](#parameter-diagnosticsettingslogcategoriesandgroupscategory) | string | Name of a Diagnostic Log category for a resource type this setting is applied to. Set the specific logs to collect here. |
| [`categoryGroup`](#parameter-diagnosticsettingslogcategoriesandgroupscategorygroup) | string | Name of a Diagnostic Log category group for a resource type this setting is applied to. Set to `allLogs` to collect all logs. |
| [`enabled`](#parameter-diagnosticsettingslogcategoriesandgroupsenabled) | bool | Enable or disable the category explicitly. Default is `true`. |

### Parameter: `diagnosticSettings.logCategoriesAndGroups.category`

Name of a Diagnostic Log category for a resource type this setting is applied to. Set the specific logs to collect here.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.logCategoriesAndGroups.categoryGroup`

Name of a Diagnostic Log category group for a resource type this setting is applied to. Set to `allLogs` to collect all logs.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.logCategoriesAndGroups.enabled`

Enable or disable the category explicitly. Default is `true`.

- Required: No
- Type: bool

### Parameter: `diagnosticSettings.marketplacePartnerResourceId`

The full ARM resource ID of the Marketplace resource to which you would like to send Diagnostic Logs.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.name`

The name of diagnostic setting.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.storageAccountResourceId`

Resource ID of the diagnostic storage account. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub.

- Required: No
- Type: string

### Parameter: `diagnosticSettings.workspaceResourceId`

Resource ID of the diagnostic log analytics workspace. For security reasons, it is recommended to set diagnostic settings to send data to either storage account, log analytics workspace or event hub.

- Required: No
- Type: string

### Parameter: `domains`

Per-domain subscription/type discovery mapping for the four required domains. A domain absent here, or with no subscriptionIds, is still created as a model but with no discovery rule.

- Required: No
- Type: object
- Default: `{}`

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`connectivity`](#parameter-domainsconnectivity) | object | Discovery configuration for the connectivity domain. |
| [`identity`](#parameter-domainsidentity) | object | Discovery configuration for the identity domain. |
| [`management`](#parameter-domainsmanagement) | object | Discovery configuration for the management domain. |
| [`security`](#parameter-domainssecurity) | object | Discovery configuration for the security domain. |

### Parameter: `domains.connectivity`

Discovery configuration for the connectivity domain.

- Required: No
- Type: object

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`resourceTypes`](#parameter-domainsconnectivityresourcetypes) | array | Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set. |
| [`subscriptionIds`](#parameter-domainsconnectivitysubscriptionids) | array | Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule. |

### Parameter: `domains.connectivity.resourceTypes`

Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set.

- Required: No
- Type: array

### Parameter: `domains.connectivity.subscriptionIds`

Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule.

- Required: No
- Type: array

### Parameter: `domains.identity`

Discovery configuration for the identity domain.

- Required: No
- Type: object

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`resourceTypes`](#parameter-domainsidentityresourcetypes) | array | Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set. |
| [`subscriptionIds`](#parameter-domainsidentitysubscriptionids) | array | Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule. |

### Parameter: `domains.identity.resourceTypes`

Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set.

- Required: No
- Type: array

### Parameter: `domains.identity.subscriptionIds`

Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule.

- Required: No
- Type: array

### Parameter: `domains.management`

Discovery configuration for the management domain.

- Required: No
- Type: object

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`resourceTypes`](#parameter-domainsmanagementresourcetypes) | array | Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set. |
| [`subscriptionIds`](#parameter-domainsmanagementsubscriptionids) | array | Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule. |

### Parameter: `domains.management.resourceTypes`

Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set.

- Required: No
- Type: array

### Parameter: `domains.management.subscriptionIds`

Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule.

- Required: No
- Type: array

### Parameter: `domains.security`

Discovery configuration for the security domain.

- Required: No
- Type: object

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`resourceTypes`](#parameter-domainssecurityresourcetypes) | array | Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set. |
| [`subscriptionIds`](#parameter-domainssecuritysubscriptionids) | array | Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule. |

### Parameter: `domains.security.resourceTypes`

Resource-type override for this domain's discovery. Omitted uses the reviewed domain default; an explicit empty array disables the rule even when subscriptionIds is set.

- Required: No
- Type: array

### Parameter: `domains.security.subscriptionIds`

Explicitly selected subscription IDs for this domain's discovery. Absent or empty omits the discovery rule.

- Required: No
- Type: array

### Parameter: `enableApplicationAggregation`

Enables the optional Application Landing Zones aggregation model. Off by default. Consumes existing application Health Models only; never authors application models or vends subscriptions.

- Required: No
- Type: bool
- Default: `False`

### Parameter: `enableTelemetry`

Enable/Disable usage telemetry for module.

- Required: No
- Type: bool
- Default: `True`

### Parameter: `existingUserAssignedIdentityResourceId`

Resource ID of an existing user-assigned managed identity to reference for discovery instead of creating one. Referenced as `existing`, never adopted as owned.

- Required: No
- Type: string

### Parameter: `lock`

The lock settings applied to every model created by this pattern.

- Required: No
- Type: object

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`kind`](#parameter-lockkind) | string | Specify the type of lock. |
| [`name`](#parameter-lockname) | string | Specify the name of lock. |
| [`notes`](#parameter-locknotes) | string | Specify the notes of the lock. |

### Parameter: `lock.kind`

Specify the type of lock.

- Required: No
- Type: string
- Allowed:
  ```Bicep
  [
    'CanNotDelete'
    'None'
    'ReadOnly'
  ]
  ```

### Parameter: `lock.name`

Specify the name of lock.

- Required: No
- Type: string

### Parameter: `lock.notes`

Specify the notes of the lock.

- Required: No
- Type: string

### Parameter: `roleAssignments`

Inbound role assignments applied uniformly to every model created by this pattern. Distinct from the outbound discovery Reader grants this pattern manages separately (see D3).

- Required: No
- Type: array

**Required parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`principalId`](#parameter-roleassignmentsprincipalid) | string | The principal ID of the principal (user/group/identity) to assign the role to. |
| [`roleDefinitionIdOrName`](#parameter-roleassignmentsroledefinitionidorname) | string | The role to assign. You can provide either the display name of the role definition, the role definition GUID, or its fully qualified ID in the following format: '/providers/Microsoft.Authorization/roleDefinitions/c2f4ef07-c644-48eb-af81-4b1b4947fb11'. |

**Optional parameters**

| Parameter | Type | Description |
| :-- | :-- | :-- |
| [`condition`](#parameter-roleassignmentscondition) | string | The conditions on the role assignment. This limits the resources it can be assigned to. e.g.: @Resource[Microsoft.Storage/storageAccounts/blobServices/containers:ContainerName] StringEqualsIgnoreCase "foo_storage_container". |
| [`conditionVersion`](#parameter-roleassignmentsconditionversion) | string | Version of the condition. |
| [`delegatedManagedIdentityResourceId`](#parameter-roleassignmentsdelegatedmanagedidentityresourceid) | string | The Resource Id of the delegated managed identity resource. |
| [`description`](#parameter-roleassignmentsdescription) | string | The description of the role assignment. |
| [`name`](#parameter-roleassignmentsname) | string | The name (as GUID) of the role assignment. If not provided, a GUID will be generated. |
| [`principalType`](#parameter-roleassignmentsprincipaltype) | string | The principal type of the assigned principal ID. |

### Parameter: `roleAssignments.principalId`

The principal ID of the principal (user/group/identity) to assign the role to.

- Required: Yes
- Type: string

### Parameter: `roleAssignments.roleDefinitionIdOrName`

The role to assign. You can provide either the display name of the role definition, the role definition GUID, or its fully qualified ID in the following format: '/providers/Microsoft.Authorization/roleDefinitions/c2f4ef07-c644-48eb-af81-4b1b4947fb11'.

- Required: Yes
- Type: string

### Parameter: `roleAssignments.condition`

The conditions on the role assignment. This limits the resources it can be assigned to. e.g.: @Resource[Microsoft.Storage/storageAccounts/blobServices/containers:ContainerName] StringEqualsIgnoreCase "foo_storage_container".

- Required: No
- Type: string

### Parameter: `roleAssignments.conditionVersion`

Version of the condition.

- Required: No
- Type: string
- Allowed:
  ```Bicep
  [
    '2.0'
  ]
  ```

### Parameter: `roleAssignments.delegatedManagedIdentityResourceId`

The Resource Id of the delegated managed identity resource.

- Required: No
- Type: string

### Parameter: `roleAssignments.description`

The description of the role assignment.

- Required: No
- Type: string

### Parameter: `roleAssignments.name`

The name (as GUID) of the role assignment. If not provided, a GUID will be generated.

- Required: No
- Type: string

### Parameter: `roleAssignments.principalType`

The principal type of the assigned principal ID.

- Required: No
- Type: string
- Allowed:
  ```Bicep
  [
    'Device'
    'ForeignGroup'
    'Group'
    'ServicePrincipal'
    'User'
  ]
  ```

### Parameter: `tags`

Tags applied to every model created by this pattern.

- Required: No
- Type: object

## Outputs

| Output | Type | Description |
| :-- | :-- | :-- |
| `discoveryIdentityPrincipalId` | string | The principal ID of the discovery user-assigned managed identity. |
| `discoveryIdentityResourceId` | string | The resource ID of the discovery user-assigned managed identity (existing or newly created). |
| `domainResourceIds` |  | The resource IDs of the four required domain models, keyed by domain, plus the optional Application Landing Zones aggregation model. |
| `parentResourceId` | string | The resource ID of the parent Health Model. |
| `resourceGroupName` | string | The name of the resource group the models were deployed into. |

## Cross-referenced modules

This section gives you an overview of all local-referenced module files (i.e., other modules that are referenced in this module) and all remote-referenced files (i.e., Bicep modules that are referenced from a Bicep Registry or Template Specs).

| Reference | Type |
| :-- | :-- |
| `avm/res/cloud-health/healthmodel` | Local reference |
| `br/public:avm/res/authorization/role-assignment/rg-scope:0.1.1` | Remote reference |
| `br/public:avm/res/authorization/role-assignment/sub-scope:0.1.1` | Remote reference |
| `br/public:avm/res/managed-identity/user-assigned-identity:0.6.0` | Remote reference |
| `br/public:avm/utl/types/avm-common-types:0.7.0` | Remote reference |

## Data Collection

The software may collect information about you and your use of the software and send it to Microsoft. Microsoft may use this information to provide services and improve our products and services. You may turn off the telemetry as described in the [repository](https://aka.ms/avm/telemetry). There are also some features in the software that may enable you and Microsoft to collect data from users of your applications. If you use these features, you must comply with applicable law, including providing appropriate notices to users of your applications together with a copy of Microsoft's privacy statement. Our privacy statement is located at <https://go.microsoft.com/fwlink/?LinkID=824704>. You can learn more about data collection and use in the help documentation and our privacy statement. Your use of the software operates as your consent to these practices.
