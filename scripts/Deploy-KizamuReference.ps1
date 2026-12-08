#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $ReleaseDirectory,
    [Parameter(Mandatory)][string] $DocumentationSiteId,
    [Parameter(Mandatory)][ValidatePattern('(?-i)\Asha256:[0-9a-f]{64}\z')][string] $Digest
)

$ErrorActionPreference = 'Stop'

function Invoke-AzureChecked {
    param([Parameter(Mandatory)][string[]] $Arguments)

    $output = & az @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "az $($Arguments[0]) が終了コード $LASTEXITCODE で失敗しました。"
    }
    $output
}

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
$previousToken = $env:SWA_CLI_DEPLOYMENT_TOKEN
$tokenChanged = $false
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

    $resourceJson = Invoke-AzureChecked -Arguments @(
        'resource', 'show', '--ids', $DocumentationSiteId,
        '--query', '{type:type,hostname:properties.defaultHostname}', '-o', 'json'
    )
    $resource = $resourceJson | ConvertFrom-Json -AsHashtable -NoEnumerate
    if ($resource -isnot [System.Collections.IDictionary] -or
        $resource['type'] -ine 'Microsoft.Web/staticSites' -or
        $resource['hostname'] -isnot [string] -or
        [uri]::CheckHostName($resource['hostname']) -ne [UriHostNameType]::Dns) {
        throw '指定したリソースが Static Web App ではないか、ホスト名がありません。'
    }

    $repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
    $tokenOutput = Invoke-AzureChecked -Arguments @(
        'resource', 'invoke-action', '--ids', $DocumentationSiteId, '--action', 'listSecrets',
        '--api-version', '2024-11-01', '--query', 'properties.apiKey', '-o', 'tsv'
    )
    $tokens = @($tokenOutput | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($tokens.Count -ne 1) {
        throw 'デプロイトークンを1件取得できませんでした。'
    }

    $env:SWA_CLI_DEPLOYMENT_TOKEN = [string]$tokens[0]
    $tokenChanged = $true
    $npmArguments = @('--prefix', $repository, 'run', '--silent', 'deploy:reference', '--', $stagePath, '--env', 'production')
    $null = & npm @npmArguments 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "npm run deploy:reference が終了コード $LASTEXITCODE で失敗しました。"
    }
} finally {
    if ($tokenChanged) {
        $env:SWA_CLI_DEPLOYMENT_TOKEN = $previousToken
    }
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

$baseUri = [uri]"https://$($resource['hostname'])"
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