BeforeDiscovery {
    $subscription = '00000000-0000-0000-0000-000000000001'
    $externalSubscription = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
    $cases = @(
        @{ Case = 'defaults'; Configuration = ''; Models = 5; NewIdentities = 1; SubscriptionGrants = @(); RgGrant = $true }
        @{ Case = 'app-disabled'; Configuration = "param enableApplicationAggregation = false`nparam applicationSubscriptionIds = []"; Models = 5; NewIdentities = 1; SubscriptionGrants = @(); RgGrant = $true }
        @{ Case = 'empty-types'; Configuration = "param domains = { connectivity: { subscriptionIds: ['22222222-2222-2222-2222-222222222222'], resourceTypes: [] } }"; Models = 5; NewIdentities = 1; SubscriptionGrants = @(); RgGrant = $true }
        @{ Case = 'current-subscription'; Configuration = "param domains = { management: { subscriptionIds: ['$subscription'] } }"; Models = 5; NewIdentities = 1; SubscriptionGrants = @($subscription); RgGrant = $false }
        @{
            Case = 'case-duplicates'
            Configuration = @"
param enableApplicationAggregation = true
param applicationSubscriptionIds = ['AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE']
param domains = {
  security: { subscriptionIds: ['$externalSubscription', 'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE'] }
  identity: { subscriptionIds: ['$externalSubscription'], resourceTypes: ['microsoft.keyvault/vaults'] }
  connectivity: { subscriptionIds: ['22222222-2222-2222-2222-222222222222'], resourceTypes: [] }
}
"@
            Models = 6
            NewIdentities = 1
            SubscriptionGrants = @($externalSubscription)
            RgGrant = $true
        }
        @{
            Case = 'existing-identity'
            Configuration = "param existingUserAssignedIdentityResourceId = '/subscriptions/$subscription/resourceGroups/shared/providers/Microsoft.ManagedIdentity/userAssignedIdentities/shared-reader'"
            Models = 5
            NewIdentities = 0
            SubscriptionGrants = @()
            RgGrant = $true
        }
    )
}

BeforeAll {
    $moduleRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    $subscription = '00000000-0000-0000-0000-000000000001'
    $readerRole = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'

    function Get-PatternSnapshot {
        param([string] $Case, [string] $Configuration, [string] $Name = 'alz', [switch] $ConcreteDeployment)

        $directory = New-Item -ItemType Directory -Path (Join-Path $TestDrive "$Case-$Name") -Force
        $modulePath = [IO.Path]::GetRelativePath($directory.FullName, (Join-Path $moduleRoot 'main.bicep')).Replace('\', '/')
        $parameters = Join-Path $directory.FullName 'main.bicepparam'
        @"
using '$modulePath'
param name = '$Name'
param location = 'eastus'
param enableTelemetry = false
$Configuration
"@ | Set-Content -LiteralPath $parameters
        $snapshotArguments = @('snapshot', $parameters, '--mode', 'Overwrite', '--subscription-id', $subscription, '--resource-group', 'rg-health-tests', '--location', 'eastus')
        if ($ConcreteDeployment) {
            $snapshotArguments += @('--deployment-name', 'health-model-native-test')
        }
        $diagnostics = (& bicep @snapshotArguments 2>&1 | Out-String)
        $exitCode = $LASTEXITCODE
        $snapshotPath = Join-Path $directory.FullName 'main.snapshot.json'
        [pscustomobject]@{
            ExitCode = $exitCode
            Diagnostics = $diagnostics
            Snapshot = if (Test-Path $snapshotPath) { Get-Content -Raw $snapshotPath | ConvertFrom-Json -Depth 100 } else { $null }
        }
    }
}

Describe 'Platform Health Model native local deployment evaluation' {
    It 'fully evaluates <Case> with a concrete deployment name' -TestCases $cases -Tag 'ProviderReadiness' {
        param($Case, $Configuration, $Models)
        $result = Get-PatternSnapshot -Case "concrete-$Case" -Configuration $Configuration -ConcreteDeployment
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $result.Snapshot.diagnostics | Should -BeNullOrEmpty
        @($result.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.CloudHealth/healthmodels').Count | Should -Be $Models
    }

    It 'evaluates <Case> without widening discovery permissions' -TestCases $cases {
        param($Case, $Configuration, $Models, $NewIdentities, $SubscriptionGrants, $RgGrant)

        $result = Get-PatternSnapshot -Case $Case -Configuration $Configuration
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $result.Snapshot | Should -Not -BeNullOrEmpty
        $result.Snapshot.diagnostics | Should -BeNullOrEmpty
        $resources = @($result.Snapshot.predictedResources)
        @($resources | Where-Object type -EQ 'Microsoft.CloudHealth/healthmodels').Count | Should -Be $Models
        @($resources | Where-Object type -EQ 'Microsoft.ManagedIdentity/userAssignedIdentities').Count | Should -Be $NewIdentities
        $grants = @($resources | Where-Object type -EQ 'Microsoft.Authorization/roleAssignments')
        $grants.Count | Should -Be ($SubscriptionGrants.Count + [int]$RgGrant)
        $subscriptionRoles = @($grants | Where-Object { $_.id.StartsWith('[subscriptionResourceId(') })
        $subscriptionRoles.Count | Should -Be $SubscriptionGrants.Count
        @($subscriptionRoles.properties.roleDefinitionId | Sort-Object) | Should -Be @(
            $SubscriptionGrants | ForEach-Object { "/subscriptions/$_/providers/Microsoft.Authorization/roleDefinitions/$readerRole" } | Sort-Object
        )
        @($grants | Where-Object { $_.id.StartsWith('[resourceId(') }).Count | Should -Be ([int]$RgGrant)
        $groups = @($resources | Where-Object { $_.type -eq 'Microsoft.CloudHealth/healthmodels/entities' })
        $groups.Count | Should -Be ($Models - 1)
        foreach ($group in $groups) {
            $group.properties.signalGroups.dependencies.PSObject.Properties.Name | Should -Contain 'ignoreUnknown'
            $group.properties.signalGroups.dependencies.ignoreUnknown | Should -BeExactly $false
        }
    }

    It 'connects application aggregation to the parent only when enabled (<Enabled>)' -TestCases @(
        @{ Enabled = $false; Configuration = ''; GroupCount = 4 }
        @{ Enabled = $true; Configuration = "param enableApplicationAggregation = true`nparam applicationSubscriptionIds = ['aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee']"; GroupCount = 5 }
    ) {
        param($Enabled, $Configuration, $GroupCount)
        $result = Get-PatternSnapshot -Case "application-parent-$Enabled" -Configuration $Configuration
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $resources = @($result.Snapshot.predictedResources)
        $groups = @($resources | Where-Object { $_.type -eq 'Microsoft.CloudHealth/healthmodels/entities' -and $_.name.StartsWith('alz-parent/') })
        $rules = @($resources | Where-Object { $_.type -eq 'Microsoft.CloudHealth/healthmodels/discoveryrules' -and $_.name.StartsWith('alz-parent/') })
        $relationships = @($resources | Where-Object { $_.type -eq 'Microsoft.CloudHealth/healthmodels/relationships' -and $_.name.StartsWith('alz-parent/') })
        $groups.Count | Should -Be $GroupCount
        $rules.Count | Should -Be $GroupCount
        $relationships.Count | Should -Be (2 * $GroupCount)
        $applicationRules = @($rules | Where-Object name -EQ 'alz-parent/discover-domain-applicationLandingZones')
        $applicationRules.Count | Should -Be ([int]$Enabled)
        if ($Enabled) {
            $query = $applicationRules[0].properties.specification.resourceGraphQuery
            $query | Should -Match "subscriptionId =~ '$subscription'"
            $query | Should -Match "resourceGroup =~ 'rg-health-tests'"
            $query | Should -Match "alzHealthModelRole.*application-aggregation"
            $query | Should -Match "alzHealthModelParent.*'alz'"
            @($relationships | Where-Object { $_.properties.childEntityName -eq 'entity-domain-applicationLandingZones' }).Count | Should -Be 1
            @($relationships | Where-Object { $_.properties.parentEntityName -eq 'entity-domain-applicationLandingZones' }).Count | Should -Be 1
        }
    }

    It 'returns only enabled domain resource keys (<Enabled>)' -TestCases @(
        @{ Enabled = $false; Configuration = ''; ExpectedKeys = @('connectivity', 'identity', 'management', 'security') }
        @{ Enabled = $true; Configuration = "param enableApplicationAggregation = true`nparam applicationSubscriptionIds = ['aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee']"; ExpectedKeys = @('applicationLandingZones', 'connectivity', 'identity', 'management', 'security') }
    ) {
        param($Enabled, $Configuration, $ExpectedKeys)
        $result = Get-PatternSnapshot -Case "application-output-$Enabled" -Configuration $Configuration
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $ids = $result.Snapshot.outputs.domainResourceIds
        @($ids.PSObject.Properties.Name | Sort-Object) | Should -Be $ExpectedKeys
        $actualIds = @($result.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.CloudHealth/healthmodels' | ForEach-Object id)
        foreach ($property in $ids.PSObject.Properties) {
            $actualIds | Should -Contain $property.Value
        }
    }

    It 'rejects explicitly enabled application aggregation without scopes' {
        $result = Get-PatternSnapshot -Case 'app-without-scopes' -Configuration 'param enableApplicationAggregation = true'
        $result.ExitCode | Should -Not -Be 0
        $result.Diagnostics | Should -Match 'applicationSubscriptionIds is empty'
    }

    It 'isolates assignment names for two instances using the same existing identity' {
        $configuration = "param existingUserAssignedIdentityResourceId = '/subscriptions/$subscription/resourceGroups/shared/providers/Microsoft.ManagedIdentity/userAssignedIdentities/shared-reader'"
        $first = Get-PatternSnapshot -Case 'ownership' -Configuration $configuration -Name 'alz-one'
        $second = Get-PatternSnapshot -Case 'ownership' -Configuration $configuration -Name 'alz-two'
        $first.ExitCode | Should -Be 0 -Because $first.Diagnostics
        $second.ExitCode | Should -Be 0 -Because $second.Diagnostics
        $firstGrant = @($first.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.Authorization/roleAssignments')[0]
        $secondGrant = @($second.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.Authorization/roleAssignments')[0]
        $firstGrant.name | Should -Not -Be $secondGrant.name
    }

    It 'rejects invalid instance name <Name>' -TestCases @(
        @{ Name = '1invalid' }
        @{ Name = 'invalid.name' }
        @{ Name = 'invalid-' }
    ) {
        param($Name)
        $result = Get-PatternSnapshot -Case 'invalid-name' -Configuration '' -Name $Name
        $result.ExitCode | Should -Not -Be 0
        $result.Diagnostics | Should -Match 'name must'
    }
}
