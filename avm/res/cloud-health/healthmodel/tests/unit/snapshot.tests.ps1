BeforeAll {
    $moduleRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent

    function Get-HealthModelSnapshot {
        param([string] $Name, [string] $Configuration = '')

        $directory = New-Item -ItemType Directory -Path (Join-Path $TestDrive ([guid]::NewGuid().ToString()))
        $modulePath = [IO.Path]::GetRelativePath($directory.FullName, (Join-Path $moduleRoot 'main.bicep')).Replace('\', '/')
        $parameters = Join-Path $directory.FullName 'main.bicepparam'
        @"
using '$modulePath'
param name = '$Name'
param location = 'eastus'
param enableTelemetry = false
$Configuration
"@ | Set-Content -LiteralPath $parameters
        $diagnostics = (& bicep snapshot $parameters --mode Overwrite --subscription-id '00000000-0000-0000-0000-000000000001' --resource-group 'rg-health-tests' --location 'eastus' 2>&1 | Out-String)
        $exitCode = $LASTEXITCODE
        $snapshotPath = Join-Path $directory.FullName 'main.snapshot.json'
        [pscustomobject]@{
            ExitCode = $exitCode
            Diagnostics = $diagnostics
            Snapshot = if (Test-Path $snapshotPath) { Get-Content -Raw $snapshotPath | ConvertFrom-Json -Depth 100 } else { $null }
        }
    }
}

Describe 'Health Model native local deployment evaluation' {
    It 'rejects invalid model name <Name>' -TestCases @(
        @{ Name = '1invalid' }
        @{ Name = 'invalid_name' }
        @{ Name = 'invalid-' }
    ) {
        param($Name)
        $result = Get-HealthModelSnapshot -Name $Name
        $result.ExitCode | Should -Not -Be 0
        $result.Diagnostics | Should -Match 'name must'
    }

    It 'accepts valid provider name boundary <Name>' -TestCases @(
        @{ Name = 'Ab1' }
        @{ Name = 'a' + ('b' * 42) + '9' }
    ) {
        param($Name)
        $result = Get-HealthModelSnapshot -Name $Name
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $result.Snapshot.diagnostics | Should -BeNullOrEmpty
        $model = @($result.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.CloudHealth/healthmodels')
        $model.Count | Should -Be 1
        $model[0].name | Should -BeExactly $Name
    }

    It 'resolves built-in monitoring role <RoleName>' -TestCases @(
        @{ RoleName = 'Monitoring Reader'; RoleDefinitionId = '43d0d8ad-25c7-4714-9337-8ba259a9fe05' }
        @{ RoleName = 'Monitoring Contributor'; RoleDefinitionId = '749f88d5-cbae-40b8-bcfc-e573ddc772fa' }
    ) {
        param($RoleName, $RoleDefinitionId)
        $configuration = @"
param roleAssignments = [
  { principalId: '00000000-0000-0000-0000-000000000001', roleDefinitionIdOrName: '$RoleName' }
]
"@
        $result = Get-HealthModelSnapshot -Name 'fixture-model' -Configuration $configuration
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $assignment = @($result.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.Authorization/roleAssignments')
        $assignment.Count | Should -Be 1
        $assignment[0].properties.roleDefinitionId | Should -Match $RoleDefinitionId
    }

    It 'rejects an unknown role display name' {
        $result = Get-HealthModelSnapshot -Name 'fixture-model' -Configuration @'
param roleAssignments = [
  { principalId: '00000000-0000-0000-0000-000000000001', roleDefinitionIdOrName: 'Monitoring Wizard' }
]
'@
        $messages = $result.Diagnostics + ($result.Snapshot.diagnostics | ConvertTo-Json -Depth 20)
        $messages | Should -Match 'must be a built-in role name, a GUID, or a role definition resource ID'
    }

    It 'assigns unique names to multiple unnamed diagnostic settings' {
        $result = Get-HealthModelSnapshot -Name 'fixture-model' -Configuration @'
param diagnosticSettings = [
  { workspaceResourceId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.OperationalInsights/workspaces/first' }
  { workspaceResourceId: '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.OperationalInsights/workspaces/second' }
]
'@
        $result.ExitCode | Should -Be 0 -Because $result.Diagnostics
        $settings = @($result.Snapshot.predictedResources | Where-Object type -EQ 'Microsoft.Insights/diagnosticSettings')
        $settings.Count | Should -Be 2
        $settings.name | Should -Contain 'fixture-model-diagnosticSettings'
        $settings.name | Should -Contain 'fixture-model-diagnosticSettings-1'
    }

    It 'reports an unknown discovery selector through the native ARM evaluator' {
        $result = Get-HealthModelSnapshot -Name 'fixture-model' -Configuration @'
param relationships = [
  { name: 'invalid-link', parentEntityName: 'fixture-model', childType: 'DiscoveryRule', childDiscoveryRuleName: 'missing-rule' }
]
'@
        $messages = $result.Diagnostics + ($result.Snapshot.diagnostics | ConvertTo-Json -Depth 20)
        $messages | Should -Match "childDiscoveryRuleName.*missing-rule.*does not match any discoveryRules"
    }
}
