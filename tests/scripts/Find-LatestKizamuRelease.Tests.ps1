#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-SelectsLatestValidReleaseCommit {
    $expectedCommit = '56789abcdef0123456789abcdef0123456789abc'
    $releaseSelectionFixture = ArrangeForTest-SelectsLatestValidReleaseCommit -Tags @(
        'latest'
        $expectedCommit
        '0123456789abcdef0123456789abcdef01234567'
        'abcdef0123456789abcdef0123456789abcdef01'
    )

    $selected = @(& $releaseSelectionFixture.FindScript -RegistryName testregistry)

    if ($selected.Count -ne 1 -or $selected[0] -cne $expectedCommit) {
        throw "期待するコミットは $expectedCommit の1件です。実際の出力は $($selected.Count) 件で、内容は [$($selected -join ', ')] です。"
    }
}

function ArrangeForTest-SelectsLatestValidReleaseCommit([string[]] $Tags) {
    Set-Alias -Name az -Value Invoke-ReleaseSelectionTestAz -Scope 1

    @{
        FindScript = Join-Path $PSScriptRoot '../../scripts/Find-LatestKizamuRelease.ps1'
        Tags = $Tags
    }
}

function Invoke-ReleaseSelectionTestAz {
    if ($args.Count -lt 3 -or $args[0] -cne 'acr' -or $args[1] -cne 'repository') {
        throw "想定外の Azure CLI 引数です。$(ConvertTo-Json -InputObject $args -Compress)"
    }
    $global:LASTEXITCODE = 0

    switch -CaseSensitive -Exact ($args[2]) {
        'list' { 'kizamu-release' }
        'show-tags' {
            $outputOption = '--output'
            if ($outputOption -cnotin $args) {
                $outputOption = '-o'
            }
            $expectedOptions = @{
                '--name' = 'testregistry'
                '--repository' = 'kizamu-release'
                '--orderby' = 'time_desc'
                $outputOption = 'tsv'
            }
            foreach ($option in $expectedOptions.GetEnumerator()) {
                $index = [Array]::IndexOf($args, $option.Key, 3)
                if ($index -lt 0 -or $args[$index + 1] -cne $option.Value) {
                    throw "Azure CLI の show-tags には $($option.Key) $($option.Value) が必要です。$(ConvertTo-Json -InputObject $args -Compress)"
                }
            }
            $releaseSelectionFixture.Tags
        }
        default {
            throw "想定外の Azure CLI 引数です。$(ConvertTo-Json -InputObject $args -Compress)"
        }
    }
}

Test-SelectsLatestValidReleaseCommit
Write-Output '登録日時が最新の有効なリリースコミットを1件返します。'
