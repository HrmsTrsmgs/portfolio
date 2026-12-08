#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-WaitsForPublishedPortfolioVersion([string] $Root) {
    $portfolioFixture = ArrangeForTest-WaitsForPublishedPortfolioVersion $Root

    & (Join-Path $Root 'scripts/Deploy-PortfolioSite.ps1') -SiteId $portfolioFixture.SiteId

    if (($portfolioFixture.RequestedPaths -join ' ') -cne '/ / /styles.css') {
        throw '配備した版のトップページを取得するまで再確認し、その後 styles.css を確認することを期待しました。'
    }
}

function ArrangeForTest-WaitsForPublishedPortfolioVersion([string] $Root) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../../scripts') -Destination $Root -Recurse
    $site = Join-Path $Root 'site'
    $null = New-Item -ItemType Directory -Path $site
    $index = '<h1>Portfolio</h1>'
    $stylesheet = 'body { color: navy; }'
    Set-Content -LiteralPath (Join-Path $site 'index.html') -Value $index -NoNewline -Encoding utf8
    Set-Content -LiteralPath (Join-Path $site 'styles.css') -Value $stylesheet -NoNewline -Encoding utf8

    Set-Alias -Name az -Value Invoke-PortfolioTestAz -Scope 1
    Set-Alias -Name npm -Value Invoke-PortfolioTestNpm -Scope 1
    Set-Alias -Name Invoke-WebRequest -Value Invoke-PortfolioTestWebRequest -Scope 1
    Set-Alias -Name Start-Sleep -Value Invoke-PortfolioTestSleep -Scope 1

    @{
        SiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/portfolio'
        Site = $site
        Hostname = 'fixture.azurestaticapps.net'
        DeploymentToken = 'fixture-portfolio-token'
        Index = $index
        Stylesheet = $stylesheet
        Deployed = $false
        RequestedPaths = [System.Collections.Generic.List[string]]::new()
    }
}

function Invoke-PortfolioTestAz {
    $global:LASTEXITCODE = 0
    if ($args[0] -ceq 'resource' -and $args[1] -ceq 'show') {
        if ((Get-PortfolioTestOption $args '--ids') -cne $portfolioFixture.SiteId) {
            throw '指定した Static Web App を Azure CLI で参照することを期待しました。'
        }
        @{
            id = $portfolioFixture.SiteId
            type = 'Microsoft.Web/staticSites'
            hostname = $portfolioFixture.Hostname
        } | ConvertTo-Json -Compress
        return
    }
    if ($args[0] -ceq 'resource' -and $args[1] -ceq 'invoke-action') {
        throw 'デプロイトークン取得に旧コマンド az resource invoke-action が呼び出されました。'
    }
    if ($args[0] -ceq 'rest' -and
        (Get-PortfolioTestOption $args '--method') -ceq 'post' -and
        (Get-PortfolioTestOption $args '--url') -ceq "https://management.azure.com$($portfolioFixture.SiteId)/listSecrets?api-version=2024-11-01" -and
        (Get-PortfolioTestOption $args '--query') -ceq 'properties.apiKey' -and
        (Get-PortfolioTestOption $args '-o') -ceq 'tsv') {
        $portfolioFixture.DeploymentToken
        return
    }
    throw 'Static Web Apps の List Secrets REST API からデプロイトークンを取得することを期待しました。'
}

function Invoke-PortfolioTestNpm {
    $global:LASTEXITCODE = 0
    if ($portfolioFixture.Site -cnotin $args -or (Get-PortfolioTestOption $args '--env') -cne 'production') {
        throw 'リポジトリの site/ を production に配備することを期待しました。'
    }
    if ($env:SWA_CLI_DEPLOYMENT_TOKEN -cne $portfolioFixture.DeploymentToken -or
        $args -clike "*$($portfolioFixture.DeploymentToken)*") {
        throw 'デプロイトークンは SWA_CLI_DEPLOYMENT_TOKEN で渡すことを期待しました。'
    }
    $portfolioFixture.Deployed = $true
}

function Get-PortfolioTestOption([string[]] $Arguments, [string] $Name) {
    $index = [Array]::IndexOf($Arguments, $Name)
    if ($index -ge 0 -and $index + 1 -lt $Arguments.Count) {
        $Arguments[$index + 1]
    }
}

function Invoke-PortfolioTestSleep {}

function Invoke-PortfolioTestWebRequest([uri] $Uri) {
    if (-not $portfolioFixture.Deployed -or $Uri.Scheme -cne 'https' -or $Uri.Host -cne $portfolioFixture.Hostname) {
        throw '配備後、対象の Static Web App を HTTPS で確認することを期待しました。'
    }
    $portfolioFixture.RequestedPaths.Add($Uri.AbsolutePath)
    $content = switch -CaseSensitive ($Uri.AbsolutePath) {
        '/' {
            if ($portfolioFixture.RequestedPaths.Count -eq 1) { '<h1>Previous portfolio</h1>' }
            else { $portfolioFixture.Index }
        }
        '/styles.css' { $portfolioFixture.Stylesheet }
        default { throw '公開先のトップページと styles.css へのアクセスを期待しました。' }
    }
    @{
        StatusCode = 200
        RawContentStream = [IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($content))
    }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "deploy-portfolio-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
$previousToken = $env:SWA_CLI_DEPLOYMENT_TOKEN
try {
    Test-WaitsForPublishedPortfolioVersion $testDirectory
} finally {
    $env:SWA_CLI_DEPLOYMENT_TOKEN = $previousToken
    $directory = Get-Item -LiteralPath $testDirectory
    if ($directory.FullName -cne $testDirectory -or ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw '削除対象がテスト専用の一時ディレクトリであることを確認できませんでした。'
    }
    Remove-Item -LiteralPath $directory.FullName -Recurse -Force
}

Write-Output 'ポートフォリオを配備し、その版のトップページと styles.css を公開先で確認します。'
