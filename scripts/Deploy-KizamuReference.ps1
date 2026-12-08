#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $ReleaseDirectory,
    [Parameter(Mandatory)][string] $DocumentationSiteId,
    [Parameter(Mandatory)][ValidatePattern('(?-i)\Asha256:[0-9a-f]{64}\z')][string] $Digest
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'Publish-StaticWebApp.ps1')

$releasePath = [IO.Path]::GetFullPath($ReleaseDirectory, (Get-Location).ProviderPath)
$manifestPath = Join-Path $releasePath 'release.json'
$archivePath = Join-Path $releasePath 'reference.zip'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf) -or -not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
    throw 'リリース情報または仕様書 ZIP がありません。'
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
if ($manifest -isnot [System.Collections.IDictionary]) {
    throw 'リリース情報が JSON オブジェクトではありません。'
}
& (Join-Path $PSScriptRoot 'Assert-KizamuReferenceArchive.ps1') -Manifest $manifest -ReferencePath $archivePath

$expectedPages = 'index.html', 'openapi/index.html', 'dotnet/index.html', 'typescript/index.html'
$tempRoot = [IO.Path]::TrimEndingDirectorySeparator((Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName)
$stagePath = $null
try {
    do {
        $stagePath = Join-Path $tempRoot ".deploy-kizamu-reference-$([guid]::NewGuid().ToString('N'))"
    } while (Test-Path -LiteralPath $stagePath)
    $null = [IO.Directory]::CreateDirectory($stagePath)

    [IO.Compression.ZipFile]::ExtractToDirectory($archivePath, $stagePath)
    foreach ($page in $expectedPages) {
        if (-not (Test-Path -LiteralPath (Join-Path $stagePath $page) -PathType Leaf)) {
            throw "仕様書 ZIP に $page がありません。"
        }
    }
    Set-Content -LiteralPath (Join-Path $stagePath 'release-id.txt') -Value $Digest -Encoding utf8

    $baseUri = Publish-StaticWebAppContent -SiteId $DocumentationSiteId -ContentDirectory $stagePath
} finally {
    if ($stagePath -and (Test-Path -LiteralPath $stagePath)) {
        $directory = Get-Item -LiteralPath $stagePath -Force
        if ($directory.FullName -cne $stagePath -or
            (Split-Path -Parent $directory.FullName) -cne $tempRoot -or
            $directory.Name -cnotmatch '\A\.deploy-kizamu-reference-[0-9a-f]{32}\z' -or
            ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw '削除対象がこの実行で作成した一時ディレクトリであることを確認できませんでした。'
        }
        Remove-Item -LiteralPath $directory.FullName -Recurse -Force
    }
}

$markerUri = [uri]::new($baseUri, '/release-id.txt')
$published = $false
for ($attempt = 1; $attempt -le 6; $attempt++) {
    try {
        $response = Invoke-WebRequest -Uri $markerUri -TimeoutSec 60 -MaximumRedirection 0 -Headers @{ 'Cache-Control' = 'no-cache' }
        if ($response.StatusCode -eq 200 -and $response.Content.Trim() -ceq $Digest) {
            $published = $true
            break
        }
    } catch {
        if ($attempt -eq 6) { throw }
    }
    if ($attempt -lt 6) { Start-Sleep -Seconds 5 }
}
if (-not $published) {
    throw '公開先のリリースダイジェストが指定値と一致しませんでした。'
}

foreach ($page in $expectedPages) {
    $pageUri = [uri]::new($baseUri, '/' + $page)
    $response = Invoke-WebRequest -Uri $pageUri -TimeoutSec 60 -MaximumRedirection 0
    if ($response.StatusCode -ne 200) {
        throw "公開先の $page が HTTP 200 を返しませんでした。"
    }
}