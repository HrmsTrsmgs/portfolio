#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-SkipsFetchWhenReleaseDigestIsPublished([string] $Root) {
    $commit = '0123456789abcdef0123456789abcdef01234567'
    $digest = 'sha256:' + ('a' * 64)
    $documentationSiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/fixture-docs'
    $publishedReleaseFixture = ArrangeForTest-SkipsFetchWhenReleaseDigestIsPublished -Root $Root -ReleaseDigest $digest -PublishedDigest $digest

    & (Join-Path $PSScriptRoot '../../scripts/Fetch-KizamuRelease.ps1') -RegistryName testregistry -Commit $commit `
        -DocumentationSiteId $documentationSiteId -OutputDirectory $publishedReleaseFixture.OutputDirectory
    if ($LASTEXITCODE -ne 0) {
        throw '公開済みのリリースを正常終了で省略できませんでした。'
    }

    $expectedCalls = @(
        @('acr', 'show', '--name', 'testregistry', '--query', 'loginServer', '-o', 'tsv'),
        @('acr', 'repository', 'show', '--name', 'testregistry', '--image', "kizamu-release:$commit", '--query', 'digest', '-o', 'tsv'),
        @('resource', 'show', '--ids', $documentationSiteId, '--query', 'tags.kizamuReleaseDigest', '-o', 'tsv')
    )
    $actualCalls = $publishedReleaseFixture.Calls.ToArray()
    if ((ConvertTo-Json -InputObject $actualCalls -Compress) -cne (ConvertTo-Json -InputObject $expectedCalls -Compress)) {
        throw '候補のダイジェストを解決し、指定した仕様書サイトで公開済みのダイジェストを確認する呼び出しが期待と異なります。'
    }

    if (Test-Path -LiteralPath $publishedReleaseFixture.OutputDirectory) {
        throw '公開済みのリリースの出力先が作られました。'
    }
}

function ArrangeForTest-SkipsFetchWhenReleaseDigestIsPublished([string] $Root, [string] $ReleaseDigest, [string] $PublishedDigest) {
    Set-Alias -Name az -Value Invoke-PublishedReleaseTestAz -Scope 1
    Set-Alias -Name docker -Value Invoke-PublishedReleaseTestDocker -Scope 1

    @{
        OutputDirectory = Join-Path $Root 'received'
        ReleaseDigest = $ReleaseDigest
        PublishedDigest = $PublishedDigest
        Calls = [System.Collections.Generic.List[object]]::new()
    }
}

function Invoke-PublishedReleaseTestAz {
    $azArguments = @($args -cne '--only-show-errors')
    $publishedReleaseFixture.Calls.Add($azArguments)
    $global:LASTEXITCODE = 0

    switch -Exact ($azArguments[0..1] -join ' ') {
        'acr show' { 'fixture.azurecr.io' }
        'acr repository' { $publishedReleaseFixture.ReleaseDigest }
        'resource show' { $publishedReleaseFixture.PublishedDigest }
        default { throw '公開済みのリリースの確認後に Azure CLI の追加操作が実行されました。' }
    }
}

function Invoke-PublishedReleaseTestDocker {
    throw '公開済みのリリースの取得で Docker が呼び出されました。'
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "skip-published-kizamu-release-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
try {
    Test-SkipsFetchWhenReleaseDigestIsPublished $testDirectory
} finally {
    $directory = Get-Item -LiteralPath $testDirectory
    if (
        $directory.FullName -cne $testDirectory -or
        ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)
    ) {
        throw '削除対象がテスト専用の一時ディレクトリであることを確認できませんでした。'
    }
    Remove-Item -LiteralPath $directory.FullName -Recurse -Force
}

Write-Output '公開済みのダイジェストと一致するリリースは取得を省略します。'
