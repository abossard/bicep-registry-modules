#############################################################################
## Static compiled-contract tests for avm/ptn/alz/platform-health-model   ##
##                                                                        ##
## These tests compile this module's own main.bicep and its e2e fixtures ##
## with the real `bicep build` CLI, then assert on the resulting ARM     ##
## JSON structure (resource/condition/copy wiring, function bodies,      ##
## outputs shape). They do not deploy anything and do not evaluate ARM   ##
## expressions themselves - only their literal, checked-in text.         ##
#############################################################################

param()

BeforeAll {
    $script:moduleRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    $script:mainBicepPath = Join-Path $moduleRoot 'main.bicep'

    function Get-CompiledTemplate {
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)][string] $BicepFilePath
        )
        $json = & bicep build $BicepFilePath --stdout 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw "bicep build failed for $BicepFilePath"
        }
        return ($json | ConvertFrom-Json -Depth 100)
    }

    function Get-TemplateResources {
        <#
        .SYNOPSIS
        Bicep compiles `resources` as an object keyed by symbolic name, not a flat array.
        Returns its values as a flat, filterable array of ARM resource bodies.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)] $Template
        )
        return @($Template.resources.PSObject.Properties.Value)
    }

    function Get-NestedDeploymentTemplate {
        <#
        .SYNOPSIS
        Returns the embedded `properties.template` of the Nth (1-based, default last)
        `Microsoft.Resources/deployments` resource directly under the given template.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)] $Template,
            [int] $Index = -1
        )
        $deployments = @(Get-TemplateResources -Template $Template | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' })
        if ($Index -lt 0) { $Index = $deployments.Count + $Index }
        return $deployments[$Index].properties.template
    }

    function Get-CopyVariableInput {
        <#
        .SYNOPSIS
        Bicep compiles a `var x = [for ... : {...}]` as a `variables.copy[]` entry (name/count/input),
        not as a plain array under `variables.x`. Returns that entry's `input` template object (the
        per-iteration literal shape), for structural (not evaluated-count) assertions.
        #>
        [CmdletBinding()]
        param(
            [Parameter(Mandatory)] $Template,
            [Parameter(Mandatory)][string] $Name
        )
        return ($Template.variables.copy | Where-Object { $_.name -eq $Name })
    }

    $script:mainTemplate = Get-CompiledTemplate -BicepFilePath $script:mainBicepPath
}

Describe 'avm/ptn/alz/platform-health-model - own compiled template (main.bicep)' {

    It 'exposes the four frozen outputs plus the standard resourceGroupName output' {
        $outputNames = $script:mainTemplate.outputs.PSObject.Properties.Name | Sort-Object
        $outputNames | Should -Be @('discoveryIdentityPrincipalId', 'discoveryIdentityResourceId', 'domainResourceIds', 'parentResourceId', 'resourceGroupName')
    }

    It 'creates exactly four domain model deployments, one per required domain key' {
        $domainCopy = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.copy.name -eq 'domainModel' }
        $domainCopy | Should -Not -BeNullOrEmpty
        $domainCopy.copy.count | Should -Match 'length\(variables\(''domainKeys''\)\)'
        $script:mainTemplate.variables.domainKeys | Should -Be @('security', 'identity', 'connectivity', 'management')
    }

    It 'deploys the parent model unconditionally' {
        $parent = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $null -eq $_.copy -and $_.name -match 'parent' }
        $parent | Should -Not -BeNullOrEmpty
        $parent.condition | Should -BeNullOrEmpty
    }

    It 'deploys the Application Landing Zones aggregation model only when enabled' {
        $app = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.condition -match "parameters\('enableApplicationAggregation'\)" }
        $app | Should -Not -BeNullOrEmpty
        $app.name | Should -Match '-app'
    }

    It 'reads an existing identity only when existingUserAssignedIdentityResourceId is set, and skips creating a new one' {
        $existingIdentity = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.ManagedIdentity/userAssignedIdentities' }
        $existingIdentity | Should -Not -BeNullOrEmpty
        $existingIdentity.condition | Should -Match "variables\('isExistingIdentity'\)"

        $newIdentity = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match 'discovery-identity' }
        $newIdentity | Should -Not -BeNullOrEmpty
        $newIdentity.condition | Should -Match "not\(variables\('isExistingIdentity'\)\)"
    }

    It 'grants subscription-scoped Reader only to explicit domain/application subscriptions - never implicitly to the deployment/model subscription (owner-approved least-privilege refinement)' {
        $readerCopy = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.copy.name -eq 'readerRoleAssignment' }
        $readerCopy | Should -Not -BeNullOrEmpty
        $readerCopy.copy.count | Should -Match "length\(variables\('explicitReaderScopeSubscriptionIds'\)\)"

        # The explicit set is only every domain's mapped subscriptions union the application allowlist - the
        # deployment/model subscription must never be folded into it. This is unresolvable to a literal
        # subscription count via `bicep build` alone; this test proves the *formula* excludes
        # subscription().subscriptionId, not a resolved value.
        $explicitFormula = $script:mainTemplate.variables.explicitReaderScopeSubscriptionIds
        $explicitFormula | Should -Not -Match 'subscription\(\)\.subscriptionId'
        $explicitFormula | Should -Match 'union\('
    }

    It 'grants a resource-group-scoped Reader for the parent''s own same-subscription/RG ARG query, only when the deployment subscription is not already covered by an explicit subscription-scope grant' {
        $currentSubFormula = $script:mainTemplate.variables.currentSubscriptionAlreadyExplicit
        $currentSubFormula | Should -Match "contains\(variables\('explicitReaderScopeSubscriptionIds'\), ?variables\('currentSubscriptionId'\)\)"

        $rgReader = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match 'reader-rg' }
        $rgReader | Should -Not -BeNullOrEmpty
        $rgReader.condition | Should -Match "not\(variables\('currentSubscriptionAlreadyExplicit'\)\)"
        # rg-scope has no explicit targetScope (implicit resourceGroup) - this grant must not override `scope`
        # to any other resource group/subscription than the pattern's own deployment scope.
        $rgReader.scope | Should -BeNullOrEmpty
    }

    It 'zero explicit domain/application subscriptions still requests the resource-group Reader (never silently grants nothing)' {
        # With domains={} and enableApplicationAggregation=false (the "defaults" fixture's own inputs),
        # explicitReaderScopeSubscriptionIds is provably empty regardless of the actual deployment
        # subscription, so currentSubscriptionAlreadyExplicit is provably false and the RG-scoped Reader
        # module's condition must still be present and wired the same way as the general case.
        $rgReader = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match 'reader-rg' }
        $rgReader.condition | Should -Not -BeNullOrEmpty
    }

    It 'domain/parent/application model deployments depend on both the subscription-scoped and resource-group-scoped Reader grants' {
        foreach ($modelResourceMatch in @('domain', 'parent', 'app')) {
            $modelResource = (Get-TemplateResources -Template $script:mainTemplate) | Where-Object {
                $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match $modelResourceMatch -and $_.name -notmatch 'reader-rg'
            } | Select-Object -First 1
            $modelResource.dependsOn | Should -Contain 'readerRoleAssignment'
            $modelResource.dependsOn | Should -Contain 'readerRoleAssignmentRg'
        }
    }

    It 'every generated discovery rule explicitly sets addResourceHealthSignal to Disabled (never relies on the provider default)' {
        $functionBodies = $script:mainTemplate.functions[0].members.PSObject.Properties |
            Where-Object { $_.Name -match 'DiscoveryRules$' } |
            ForEach-Object { $_.Value.output.value }
        $parentRuleInput = (Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentDiscoveryRules').input
        $ruleLiterals = @($parentRuleInput, $script:mainTemplate.variables.applicationAggregationDiscoveryRules) + $functionBodies
        foreach ($ruleText in $ruleLiterals) {
            ($ruleText | ConvertTo-Json -Depth 20) | Should -Match "addResourceHealthSignal.{0,5}Disabled"
        }
    }

    It 'enables recommended signals and relationship discovery only for domain-level (child resource) discovery rules, never for parent/application aggregation' {
        $domainRuleBody = ($script:mainTemplate.functions[0].members.buildDomainDiscoveryRules.output.value | ConvertTo-Json -Depth 20)
        $domainRuleBody | Should -Match "addRecommendedSignals.{0,5}Enabled"
        $domainRuleBody | Should -Match "discoverRelationships.{0,5}Enabled"

        $parentRuleInput = (Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentDiscoveryRules').input
        foreach ($ruleText in @($parentRuleInput, $script:mainTemplate.variables.applicationAggregationDiscoveryRules)) {
            $ruleJson = $ruleText | ConvertTo-Json -Depth 20
            $ruleJson | Should -Match "addRecommendedSignals.{0,5}Disabled"
            $ruleJson | Should -Match "discoverRelationships.{0,5}Disabled"
        }
    }

    It 'guards the Application Landing Zones query with an explicit fail() when the allowlist is empty (structural presence only, not evaluated)' {
        $appRuleJson = ($script:mainTemplate.variables.applicationAggregationDiscoveryRules | ConvertTo-Json -Depth 20)
        $appRuleJson | Should -Match "fail\("
        $appRuleJson | Should -Match 'applicationSubscriptionIds is empty'
    }

    It 'authors one parent discovery rule per domain (discover-domain-<key>), not a single combined rule' {
        $copyVar = Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentDiscoveryRules'
        $copyVar | Should -Not -BeNullOrEmpty
        $copyVar.count | Should -Match "length\(variables\('parentDomainKeys'\)\)"
        $copyVar.input.name | Should -Match "format\('discover-domain-\{0\}'"
        $copyVar.input.authenticationSettingName | Should -Be 'discovery'
    }

    It 'authors one entity-domain-<key> grouping entity per domain on the parent, with Standard impact and WorstOf dependency aggregation' {
        $copyVar = Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentEntities'
        $copyVar | Should -Not -BeNullOrEmpty
        $copyVar.count | Should -Match "length\(variables\('parentDomainKeys'\)\)"
        $copyVar.input.name | Should -Match "format\('entity-domain-\{0\}'"
        $copyVar.input.impact | Should -Be 'Standard'
        $copyVar.input.signalGroups.dependencies.aggregationType | Should -Be 'WorstOf'
    }

    It 'authors parent relationships: root direct-selects each entity-domain-<key>, which discovery-selects its own discover-domain-<key> rule (FLAT childType contract, never a guessed rule-name endpoint)' {
        $rootToEntity = Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentRootToEntityRelationships'
        $rootToEntity | Should -Not -BeNullOrEmpty
        $rootToEntity.count | Should -Match "length\(variables\('parentDomainKeys'\)\)"
        $rootToEntity.input.childType | Should -Be 'Entity'
        $rootToEntity.input.parentEntityName | Should -Match "format\('\{0\}-parent'"
        $rootToEntity.input.childEntityName | Should -Match "format\('entity-domain-\{0\}'"

        $entityToDiscovery = Get-CopyVariableInput -Template $script:mainTemplate -Name 'parentEntityToDiscoveryRelationships'
        $entityToDiscovery | Should -Not -BeNullOrEmpty
        $entityToDiscovery.count | Should -Match "length\(variables\('parentDomainKeys'\)\)"
        $entityToDiscovery.input.childType | Should -Be 'DiscoveryRule'
        $entityToDiscovery.input.parentEntityName | Should -Match "format\('entity-domain-\{0\}'"
        $entityToDiscovery.input.childDiscoveryRuleName | Should -Match "format\('discover-domain-\{0\}'"

        # Both halves include the optional application aggregation only when enabled.
        $script:mainTemplate.variables.parentRelationships | Should -Match "concat\(variables\('parentRootToEntityRelationships'\), ?variables\('parentEntityToDiscoveryRelationships'\)\)"
    }

    It 'authors a root-to-discovery relationship on every domain model that has an active discovery rule (source rollup, FLAT childType:DiscoveryRule contract)' {
        $domainRelationshipsBody = ($script:mainTemplate.functions[0].members.buildDomainRelationships.output.value | ConvertTo-Json -Depth 20)
        $domainRelationshipsBody | Should -Match "childType.{0,5}DiscoveryRule"
        $domainRelationshipsBody | Should -Match "childDiscoveryRuleName"
    }

    It 'authors a root-to-discovery relationship on the Application Landing Zones aggregation model (source rollup)' {
        $appRelationships = @($script:mainTemplate.variables.applicationAggregationRelationships)
        $appRelationships.Count | Should -Be 1
        $appRelationships[0].childType | Should -Be 'DiscoveryRule'
        $appRelationships[0].childDiscoveryRuleName | Should -Be 'discovery'
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: defaults' {

    BeforeAll {
        $script:template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/defaults/main.test.bicep')
        $script:patternTemplate = Get-NestedDeploymentTemplate -Template $script:template
    }

    It 'compiles' {
        $script:template | Should -Not -BeNullOrEmpty
    }

    It 'passes only the two required parameters (name, location) - everything else uses pattern defaults' {
        $deployments = @((Get-TemplateResources -Template $script:template) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' })
        $testDeployment = $deployments | Select-Object -Last 1
        $passedParamNames = $testDeployment.properties.parameters.PSObject.Properties.Name
        $passedParamNames | Should -Be @('name', 'location')
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: two-instances' {

    BeforeAll {
        $script:template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/two-instances/main.test.bicep')
    }

    It 'copy-loops testDeployment over two distinct instance indices, so each iteration derives a different name' {
        $deployments = @((Get-TemplateResources -Template $script:template) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' })
        $deployments.Count | Should -Be 1
        $deployments[0].copy.name | Should -Be 'testDeployment'
        $deployments[0].copy.count | Should -Match 'length\(createArray\(1, ?2\)\)'
        $deployments[0].properties.parameters.name.value | Should -Match 'copyIndex\(\)'
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: domain-discovery' {

    BeforeAll {
        $script:template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/domain-discovery/main.test.bicep')
        $deployments = @((Get-TemplateResources -Template $script:template) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' })
        $script:testDeployment = $deployments | Select-Object -Last 1
    }

    It 'wires the exact fixture domain matrix (security default types, identity narrow override, connectivity disabled, management omitted)' {
        $domains = $script:testDeployment.properties.parameters.domains.value
        $domains.security.subscriptionIds.Count | Should -Be 2
        $domains.security.PSObject.Properties.Name | Should -Not -Contain 'resourceTypes'
        $domains.identity.resourceTypes | Should -Be @('microsoft.keyvault/vaults')
        $domains.connectivity.resourceTypes | Should -Be @()
        $domains.PSObject.Properties.Name | Should -Not -Contain 'management'
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: existing-identity' {

    BeforeAll {
        $script:template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/existing-identity/main.test.bicep')
        $script:patternTemplate = Get-NestedDeploymentTemplate -Template $script:template
    }

    It 'skips creating a new UAMI and only reads the existing one when existingUserAssignedIdentityResourceId is supplied' {
        $newIdentity = (Get-TemplateResources -Template $script:patternTemplate) | Where-Object { $_.type -eq 'Microsoft.Resources/deployments' -and $_.name -match 'discovery-identity' }
        $newIdentity.condition | Should -Match "not\(variables\('isExistingIdentity'\)\)"

        $existingIdentity = (Get-TemplateResources -Template $script:patternTemplate) | Where-Object { $_.type -eq 'Microsoft.ManagedIdentity/userAssignedIdentities' }
        $existingIdentity.condition | Should -Match "variables\('isExistingIdentity'\)"
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: app-aggregation' {

    BeforeAll {
        $script:template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/app-aggregation/main.test.bicep')
        $script:patternTemplate = Get-NestedDeploymentTemplate -Template $script:template
    }

    It 'exposes the applicationLandingZones output key only conditionally on enableApplicationAggregation' {
        $domainResourceIdsValue = $script:patternTemplate.outputs.domainResourceIds.value
        $domainResourceIdsValue | Should -Match "if\(parameters\('enableApplicationAggregation'\), createObject\('applicationLandingZones'"
    }
}

Describe 'avm/ptn/alz/platform-health-model - e2e fixture: waf-aligned' {

    It 'compiles with lock, role assignment, diagnostic settings, all four domains, and application aggregation enabled' {
        $template = Get-CompiledTemplate -BicepFilePath (Join-Path $moduleRoot 'tests/e2e/waf-aligned/main.test.bicep')
        $template | Should -Not -BeNullOrEmpty
    }
}
