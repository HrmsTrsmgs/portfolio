#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $SiteId
)

$ErrorActionPreference = 'Stop'

function Test-PublishedFile {
    param(
        [Parameter(Mandatory)][uri] $Uri,
        [Parameter(Mandatory)][string] $ExpectedHash
    )

    $response = Invoke-WebRequest -Uri $Uri -TimeoutSec 60 -MaximumRedirection 0 -Headers @{ 'Cache-Control' = 'no-cache' }
    if ($response.StatusCode -ne 200 -or $response.RawContentStream -isnot [IO.Stream]) {
        return $false
    }

    $response.RawContentStream.Position = 0
    (Get-FileHash -InputStream $response.RawContentStream -Algorithm SHA256).Hash -ceq $ExpectedHash
}

$repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$siteDirectory = Join-Path $repository 'site'
$indexPath = Join-Path $siteDirectory 'index.html'
$stylesheetPath = Join-Path $siteDirectory 'styles.css'
foreach ($path in @($indexPath, $stylesheetPath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "ポートフォリオの配備ファイルがありません: $([IO.Path]::GetFileName($path))"
    }
}

$indexHash = (Get-FileHash -LiteralPath $indexPath -Algorithm SHA256).Hash
$stylesheetHash = (Get-FileHash -LiteralPath $stylesheetPath -Algorithm SHA256).Hash
. (Join-Path $PSScriptRoot 'Publish-StaticWebApp.ps1')
$baseUri = Publish-StaticWebAppContent -SiteId $SiteId -ContentDirectory $siteDirectory
if ($baseUri -isnot [uri] -or $baseUri.Scheme -cne 'https') {
    throw 'Static Web App の HTTPS 公開先を取得できませんでした。'
}

$publishedIndex = $false
for ($attempt = 1; $attempt -le 6; $attempt++) {
    try {
        if (Test-PublishedFile -Uri ([uri]::new($baseUri, '/')) -ExpectedHash $indexHash) {
            $publishedIndex = $true
            break
        }
    } catch {
        if ($attempt -eq 6) { throw }
    }
    if ($attempt -lt 6) { Start-Sleep -Seconds 5 }
}
if (-not $publishedIndex) {
    throw '公開先のトップページが配備した版と一致しませんでした。'
}

if (-not (Test-PublishedFile -Uri ([uri]::new($baseUri, '/styles.css')) -ExpectedHash $stylesheetHash)) {
    throw '公開先の styles.css が配備した版と一致しませんでした。'
}
