BeforeAll {
    $repoRoot = (Get-Item $PSScriptRoot).Parent.Parent.Parent.FullName
    . (Join-Path $repoRoot 'utilities/pipelines/sharedScripts/Set-ModuleReadMe.ps1')
    Mock Test-Url { $true }
}

Describe 'Generated usage examples describe examples without claiming deployment evidence' {
    It 'generates neutral examples for <Module> without changing the existing README' -TestCases @(
        @{ Module = 'avm/res/cloud-health/healthmodel' }
        @{ Module = 'utilities/tests/pipelines/src/testModules/avm/res/key-vault/vault' }
        @{ Module = 'utilities/tests/pipelines/src/testModules/avm/res/authorization/role-assignment/sub-scope' }
    ) {
        param($Module)
        $moduleRoot = Join-Path $repoRoot $Module
        $source = Join-Path $moduleRoot 'main.bicep'
        $readme = Join-Path $moduleRoot 'README.md'
        $before = (Get-FileHash $readme).Hash
        $template = bicep build $source --stdout 2>$null
        $LASTEXITCODE | Should -Be 0
        $testRoot = if ($Module.EndsWith('sub-scope')) { Split-Path $moduleRoot -Parent } else { $moduleRoot }
        $compiledTests = @{}
        foreach ($file in Get-ChildItem $testRoot -Filter main.test.bicep -Recurse) {
            $compiledTests[$file.FullName] = bicep build $file.FullName --stdout 2>$null | Out-String
            $LASTEXITCODE | Should -Be 0
        }
        $content = Set-ModuleReadMe -TemplateFilePath $source -ReadMeFilePath $readme -SectionsToRefresh 'Usage examples' -PassThru -PreLoadedContent @{
            TemplateFileContent = $template | ConvertFrom-Json -AsHashtable -Depth 100
            CompiledTestFiles = $compiledTests
        }
        $content | Should -Match 'The following section provides usage examples for the module\. For a full reference'
        $content | Should -Not -Match 'used to validate and deploy the module successfully'
        $content | Should -Match '### Example 1:'
        $content | Should -Match '```bicep'
        (Get-FileHash $readme).Hash | Should -BeExactly $before
    }
}
