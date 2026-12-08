#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-MergesPublishedReleaseDigestTag {
    $documentationSiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/fixture-docs'
    $digest = 'sha256:' + ('a' * 64)
    $releaseTagFixture = ArrangeForTest-MergesPublishedReleaseDigestTag

    & (Join-Path $PSScriptRoot '../../scripts/Set-PublishedKizamuRelease.ps1') -DocumentationSiteId $documentationSiteId -Digest $digest
    if (-not $? -or $LASTEXITCODE -ne 0) {
        throw '公開済みのダイジェストの記録が正常終了しませんでした。'
    }

    if ($releaseTagFixture.Calls.Count -ne 1) {
        throw "Azure CLI の呼び出しは1回必要です。実際は $($releaseTagFixture.Calls.Count) 回でした。"
    }

    Assert-MergesReleaseDigestTag -Arguments $releaseTagFixture.Calls[0] -DocumentationSiteId $documentationSiteId -Tag "kizamuReleaseDigest=$digest"
}

function ArrangeForTest-MergesPublishedReleaseDigestTag {
    Set-Alias -Name az -Value Invoke-ReleaseTagTestAz -Scope 1
    @{ Calls = [System.Collections.Generic.List[object]]::new() }
}

function Assert-MergesReleaseDigestTag([object[]] $Arguments, [string] $DocumentationSiteId, [string] $Tag) {
    if ($Arguments[0] -cne 'tag' -or $Arguments[1] -cne 'update') {
        throw "想定外の Azure CLI 引数です。$(ConvertTo-Json -InputObject $Arguments -Compress)"
    }

    $expectedOptions = @{
        '--resource-id' = $DocumentationSiteId
        '--operation' = 'Merge'
        '--tags' = $Tag
    }

    foreach ($option in $expectedOptions.GetEnumerator()) {
        $optionPattern = "^$($option.Key)(?:=|$)"
        $optionCount = @($Arguments -cmatch $optionPattern).Count
        $index = [Array]::IndexOf($Arguments, $option.Key, 2)
        if ($optionCount -ne 1 -or $index -lt 0 -or $Arguments[$index + 1] -cne $option.Value) {
            throw "Azure CLI の tag update には $($option.Key) $($option.Value) が1回必要です。$(ConvertTo-Json -InputObject $Arguments -Compress)"
        }
    }

    $tagIndex = [Array]::IndexOf($Arguments, '--tags', 2)
    $nextArgumentIndex = $tagIndex + 2
    if ($nextArgumentIndex -lt $Arguments.Count -and $Arguments[$nextArgumentIndex] -cnotmatch '^--?[A-Za-z]') {
        throw "Azure CLI の --tags に指定できる更新対象は $Tag の1件です。$(ConvertTo-Json -InputObject $Arguments -Compress)"
    }
}

function Invoke-ReleaseTagTestAz {
    $releaseTagFixture.Calls.Add(@($args))
    $global:LASTEXITCODE = 0
}

Test-MergesPublishedReleaseDigestTag
Write-Output '仕様書サイトの既存タグを保ったまま公開済みのダイジェストを記録します。'
