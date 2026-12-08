#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-WaitsForRequestedReferenceBeforeCheckingPages([string] $Root) {
    $documentationSiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/reference'
    $digest = 'sha256:' + ('7a' * 32)
    $fixture = ArrangeForTest-WaitsForRequestedReferenceBeforeCheckingPages -Root $Root

    & (Join-Path $fixture.Repository 'scripts/Deploy-KizamuReference.ps1') -ReleaseDirectory $Root -DocumentationSiteId $documentationSiteId -Digest $digest

    Assert-PublishedReferenceChecked $fixture
    if ($env:SWA_CLI_DEPLOYMENT_TOKEN -cne $fixture.PreviousToken) {
        throw '配備後に元のデプロイトークンへ戻ることを期待しました。'
    }
    if (Test-Path -LiteralPath $fixture.StagingDirectory) {
        throw '配備後に展開先が削除されることを期待しました。'
    }
}

function ArrangeForTest-WaitsForRequestedReferenceBeforeCheckingPages([string] $Root) {
    $pages = [ordered]@{
        'index.html' = '<h1>Kizamu</h1>'
        'openapi/index.html' = '<h1>OpenAPI</h1>'
        'dotnet/index.html' = '<h1>.NET</h1>'
        'typescript/index.html' = '<h1>TypeScript</h1>'
    }
    $zipPath = Join-Path $Root 'reference.zip'
    Write-ReferenceArchive -Path $zipPath -Pages $pages
    @{
        commit = '0123456789abcdef0123456789abcdef01234567'
        referenceSha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
        images = @{
            aspnetApi = 'kizamu-api@sha256:' + ('a' * 64)
            nodeApi = 'kizamu-node-api@sha256:' + ('b' * 64)
            blazor = 'kizamu-web@sha256:' + ('c' * 64)
            react = 'kizamu-react@sha256:' + ('d' * 64)
        }
    } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Root 'release.json') -Encoding utf8

    Set-Alias -Name az -Value Invoke-ReferenceTestAz -Scope 1
    Set-Alias -Name npm -Value Invoke-ReferenceTestNpm -Scope 1
    Set-Alias -Name Invoke-WebRequest -Value Invoke-ReferenceTestWebRequest -Scope 1
    Set-Alias -Name Start-Sleep -Value Invoke-ReferenceTestSleep -Scope 1
    $env:SWA_CLI_DEPLOYMENT_TOKEN = 'fixture-previous-token'
    @{
        Repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
        Hostname = 'fixture.azurestaticapps.net'
        DeploymentToken = 'fixture-deployment-token'
        PreviousToken = $env:SWA_CLI_DEPLOYMENT_TOKEN
        PreviousDigest = 'sha256:' + ('3b' * 32)
        Pages = $pages
        StagingDirectory = $null
        MarkerChecks = 0
        CheckedPages = [System.Collections.Generic.List[string]]::new()
    }
}

function Write-ReferenceArchive([string] $Path, [System.Collections.IDictionary] $Pages) {
    $archive = [IO.Compression.ZipFile]::Open($Path, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($page in $Pages.GetEnumerator()) {
            $writer = [IO.StreamWriter]::new($archive.CreateEntry($page.Key).Open())
            try {
                $writer.Write($page.Value)
            } finally {
                $writer.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }
}

function Invoke-ReferenceTestAz {
    $global:LASTEXITCODE = 0
    if ($args[0] -ceq 'resource' -and $args[1] -ceq 'show' -and
        (Get-ReferenceCliOption $args '--ids') -ceq $documentationSiteId -and
        (Get-ReferenceCliOption $args '--query')) {
        @{ id = $documentationSiteId; type = 'Microsoft.Web/staticSites'; hostname = $fixture.Hostname } | ConvertTo-Json -Compress
        return
    }
    $listSecretsUri = "https://management.azure.com$documentationSiteId/listSecrets?api-version=2024-11-01"
    if ($args[0] -ceq 'rest' -and
        (Get-ReferenceCliOption $args '--method') -ceq 'post' -and
        (Get-ReferenceCliOption $args '--url') -ceq $listSecretsUri -and
        (Get-ReferenceCliOption $args '--query') -ceq 'properties.apiKey' -and
        (Get-ReferenceCliOption $args '-o') -ceq 'tsv') {
        $fixture.DeploymentToken
        return
    }
    throw 'Static Web App の参照とデプロイトークンの取得を期待しました。'
}

function Invoke-ReferenceTestNpm {
    $global:LASTEXITCODE = 0
    if ($args[0] -cne '--prefix' -or $args[1] -cne $fixture.Repository -or
        ($args[2..6] -join ' ') -cne 'exec --no-yes -- swa deploy' -or
        (Get-ReferenceCliOption $args '--env') -cne 'production') {
        throw 'リポジトリの SWA CLI で production に配備することを期待しました。'
    }
    if ($env:SWA_CLI_DEPLOYMENT_TOKEN -cne $fixture.DeploymentToken -or $fixture.DeploymentToken -cin $args) {
        throw 'デプロイトークンは SWA_CLI_DEPLOYMENT_TOKEN で渡すことを期待しました。'
    }

    $stage = $args[7]
    foreach ($page in $fixture.Pages.GetEnumerator()) {
        if ((Get-Content -LiteralPath (Join-Path $stage $page.Key) -Raw) -cne $page.Value) {
            throw "配備する $($page.Key) の内容がリリースの内容と異なります。"
        }
    }
    if ((Get-Content -LiteralPath (Join-Path $stage 'release-id.txt') -Raw).Trim() -cne $digest) {
        throw 'release-id.txt に指定したリリースのダイジェストを期待しました。'
    }
    $fixture.StagingDirectory = $stage
}

function Get-ReferenceCliOption([string[]] $Arguments, [string] $Name) {
    $index = [Array]::IndexOf($Arguments, $Name)
    if ($index -ge 0 -and $index + 1 -lt $Arguments.Count) {
        $Arguments[$index + 1]
    }
}

function Invoke-ReferenceTestSleep {}

function Invoke-ReferenceTestWebRequest([uri] $Uri) {
    if (-not $fixture.StagingDirectory -or $Uri.Scheme -cne 'https' -or $Uri.Host -cne $fixture.Hostname) {
        throw '配備後、対象の Static Web App を HTTPS で確認することを期待しました。'
    }
    if ($env:SWA_CLI_DEPLOYMENT_TOKEN -cne $fixture.PreviousToken) {
        throw '公開先の確認中は元のデプロイトークンに戻っていることを期待しました。'
    }

    $path = if ($Uri.AbsolutePath -ceq '/') { '/index.html' } else { $Uri.AbsolutePath }
    if ($path -ceq '/release-id.txt') {
        $fixture.MarkerChecks += 1
        $publishedDigest = if ($fixture.MarkerChecks -eq 1) { $fixture.PreviousDigest } else { $digest }
        return @{ StatusCode = 200; Content = $publishedDigest }
    }
    if ($fixture.MarkerChecks -lt 2) {
        throw '指定したリリースのダイジェストを取得してから仕様書ページを確認することを期待しました。'
    }

    $page = $path.TrimStart('/')
    if (-not $fixture.Pages.Contains($page)) {
        throw '配備したマーカーまたは4つの仕様書ページへのアクセスを期待しました。'
    }
    $fixture.CheckedPages.Add($path)
    @{ StatusCode = 200; Content = $fixture.Pages[$page] }
}

function Assert-PublishedReferenceChecked([hashtable] $Fixture) {
    $expectedPages = '/index.html', '/openapi/index.html', '/dotnet/index.html', '/typescript/index.html'
    if ($Fixture.MarkerChecks -ne 2 -or
        $Fixture.CheckedPages.Count -ne $expectedPages.Count -or
        (Compare-Object $expectedPages $Fixture.CheckedPages -CaseSensitive)) {
        throw 'リリースマーカーを2回、4つの仕様書ページをそれぞれ1回確認することを期待しました。'
    }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "deploy-kizamu-reference-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
$previousToken = $env:SWA_CLI_DEPLOYMENT_TOKEN
try {
    Test-WaitsForRequestedReferenceBeforeCheckingPages $testDirectory
} finally {
    $env:SWA_CLI_DEPLOYMENT_TOKEN = $previousToken
    $directory = Get-Item -LiteralPath $testDirectory
    if ($directory.FullName -cne $testDirectory -or ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '削除対象がテスト専用の一時ディレクトリであることを確認できませんでした。'
    }
    Remove-Item -LiteralPath $directory.FullName -Recurse -Force
}

Write-Output 'Kizamu の仕様書を配備し、指定したリリースのダイジェストと4つのページを公開先で確認します。'
