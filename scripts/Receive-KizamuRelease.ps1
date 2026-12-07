#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $Image,
    [Parameter(Mandatory)]
    [ValidatePattern('\A[0-9a-fA-F]{40}\z')]
    [string] $Commit,
    [Parameter(Mandatory)]
    [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'

function Invoke-DockerChecked {
    param([Parameter(Mandatory)][string[]] $Arguments)

    $output = & docker @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "docker $($Arguments[0]) が終了コード $LASTEXITCODE で失敗しました。"
    }
    $output
}

function Assert-ReleaseManifest {
    param(
        [Parameter(Mandatory)][string] $ManifestPath,
        [Parameter(Mandatory)][string] $ExpectedCommit,
        [Parameter(Mandatory)][string] $ReferencePath
    )

    $manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
    if ($manifest -isnot [System.Collections.IDictionary]) {
        throw 'リリース情報が JSON オブジェクトではありません。'
    }
    if ($manifest['commit'] -isnot [string] -or $manifest['commit'] -cne $ExpectedCommit) {
        throw 'リリース情報の commit が指定値と一致しません。'
    }

    $expectedHash = $manifest['referenceSha256']
    if ($expectedHash -isnot [string] -or $expectedHash -cnotmatch '\A[0-9a-f]{64}\z') {
        throw 'リリース情報の referenceSha256 が不正です。'
    }
    $actualHash = (Get-FileHash -LiteralPath $ReferencePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -cne $expectedHash) {
        throw '仕様書 ZIP の SHA-256 がリリース情報と一致しません。'
    }

    $imageReferences = [ordered]@{
        aspnetApi = 'kizamu-api'
        nodeApi = 'kizamu-node-api'
        blazor = 'kizamu-web'
        react = 'kizamu-react'
    }
    $images = $manifest['images']
    if ($images -isnot [System.Collections.IDictionary]) {
        throw 'リリース情報の images が JSON オブジェクトではありません。'
    }
    $actualKeys = @($images.GetEnumerator() | ForEach-Object Key)
    $expectedKeys = @($imageReferences.Keys)
    if ($actualKeys.Count -ne $expectedKeys.Count -or @($actualKeys | Where-Object { $_ -cnotin $expectedKeys }).Count -gt 0) {
        throw 'リリース情報の images に必要な4キーがありません。'
    }
    foreach ($key in $expectedKeys) {
        $imageReference = $images[$key]
        $pattern = '\A' + [regex]::Escape($imageReferences[$key]) + '@sha256:[0-9a-f]{64}\z'
        if ($imageReference -isnot [string] -or $imageReference -cnotmatch $pattern) {
            throw "リリース情報の images.$key が不正です。"
        }
    }
}

$outputPath = [IO.Path]::GetFullPath($OutputDirectory, (Get-Location).ProviderPath)
$outputParent = Split-Path -Parent $outputPath
$null = [IO.Directory]::CreateDirectory($outputParent)
if (Test-Path -LiteralPath $outputPath) {
    throw '出力先は既に存在します。'
}

$temporaryPath = $null
$completed = $false
try {
    do {
        $temporaryPath = Join-Path $outputParent ".receive-kizamu-release-$([guid]::NewGuid().ToString('N'))"
    } while (Test-Path -LiteralPath $temporaryPath)
    $null = [IO.Directory]::CreateDirectory($temporaryPath)

    $containerId = [string](Invoke-DockerChecked -Arguments @('create', '--pull=never', '--', $Image, '/unused') | Select-Object -Last 1)
    if ($containerId -cnotmatch '\A[0-9a-f]{64}\z') {
        throw 'docker create が64桁のコンテナーIDを返しませんでした。'
    }

    $copyFailure = $null
    try {
        Invoke-DockerChecked -Arguments @('cp', "${containerId}:/reference.zip", $temporaryPath) | Out-Null
        Invoke-DockerChecked -Arguments @('cp', "${containerId}:/release.json", $temporaryPath) | Out-Null
    } catch {
        $copyFailure = $_
    }

    $removeFailure = $null
    try {
        Invoke-DockerChecked -Arguments @('rm', $containerId) | Out-Null
    } catch {
        $removeFailure = $_
    }
    if ($copyFailure) { throw $copyFailure }
    if ($removeFailure) { throw $removeFailure }

    $referencePath = Join-Path $temporaryPath 'reference.zip'
    $manifestPath = Join-Path $temporaryPath 'release.json'
    if (-not (Test-Path -LiteralPath $referencePath -PathType Leaf) -or -not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw 'コンテナーから必要なリリースファイルを受け取れませんでした。'
    }
    Assert-ReleaseManifest -ManifestPath $manifestPath -ExpectedCommit $Commit -ReferencePath $referencePath

    [IO.Directory]::Move($temporaryPath, $outputPath)
    $completed = $true
} finally {
    if (-not $completed -and $temporaryPath -and (Test-Path -LiteralPath $temporaryPath)) {
        $directory = Get-Item -LiteralPath $temporaryPath
        if (
            $directory.FullName -cne $temporaryPath -or
            (Split-Path -Parent $directory.FullName) -cne $outputParent -or
            $directory.Name -cnotmatch '\A\.receive-kizamu-release-[0-9a-f]{32}\z' -or
            ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)
        ) {
            throw '削除対象がこの実行で作成した一時ディレクトリであることを確認できませんでした。'
        }
        Remove-Item -LiteralPath $directory.FullName -Recurse -Force
    }
}