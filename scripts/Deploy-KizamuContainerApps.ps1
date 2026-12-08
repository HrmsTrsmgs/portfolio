#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $ReleaseDirectory,
    [Parameter(Mandatory)]
    [string] $RegistryName,
    [Parameter(Mandatory)]
    [string] $ResourceGroup,
    [Parameter(Mandatory)]
    [System.Collections.IDictionary] $AppNames
)

$ErrorActionPreference = 'Stop'

function Invoke-CheckedAzCommand {
    param([Parameter(Mandatory)][string[]] $Arguments)

    $output = & az @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "az $($Arguments[0]) が終了コード $LASTEXITCODE で失敗しました。"
    }
    $output
}

$imageKeysByRole = [ordered]@{
    aspnetApi = 'aspnetApi'
    nodeApi = 'nodeApi'
    blazorAspnet = 'blazor'
    blazorNode = 'blazor'
    reactAspnet = 'react'
    reactNode = 'react'
}
$requiredRoles = @($imageKeysByRole.Keys)
$actualRoles = @($AppNames.GetEnumerator() | ForEach-Object Key)
if ($actualRoles.Count -ne $requiredRoles.Count -or @($actualRoles | Where-Object { $_ -cnotin $requiredRoles }).Count -gt 0) {
    throw 'AppNames には6つの Container App 役割を指定してください。'
}

$uniqueAppNames = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($role in $requiredRoles) {
    $appName = $AppNames[$role]
    if ($appName -isnot [string] -or $appName -cnotmatch '\A[a-z](?:[a-z0-9-]{0,30}[a-z0-9])\z') {
        throw "AppNames.$role が有効な Container App 名ではありません。"
    }
    if (-not $uniqueAppNames.Add($appName)) {
        throw 'AppNames の Container App 名はすべて一意である必要があります。'
    }
}

$releasePath = [IO.Path]::GetFullPath($ReleaseDirectory, (Get-Location).ProviderPath)
$manifestPath = Join-Path $releasePath 'release.json'
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
    throw 'リリース情報 release.json がありません。'
}
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
if ($manifest -isnot [System.Collections.IDictionary]) {
    throw 'リリース情報が JSON オブジェクトではありません。'
}
$images = & (Join-Path $PSScriptRoot 'Get-KizamuReleaseImages.ps1') -Manifest $manifest

$loginServerValues = @(Invoke-CheckedAzCommand -Arguments @(
    'acr', 'show', '--name', $RegistryName, '--query', 'loginServer', '-o', 'tsv', '--only-show-errors'
))
if ($loginServerValues.Count -ne 1) {
    throw 'Azure Container Registry から単一のログインサーバーを取得できませんでした。'
}
$loginServer = [string]$loginServerValues[0]
$hostPattern = '\A(?=.{1,253}\z)[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\z'
if ($loginServer -cnotmatch $hostPattern) {
    throw 'Azure Container Registry から有効なログインサーバーを取得できませんでした。'
}

foreach ($role in $requiredRoles) {
    $appName = $AppNames[$role]
    $imageKey = $imageKeysByRole[$role]
    $image = "$loginServer/$($images[$imageKey])"
    $null = Invoke-CheckedAzCommand -Arguments @(
        'containerapp', 'update', '--name', $appName, '--resource-group', $ResourceGroup,
        '--container-name', $appName, '--image', $image, '--output', 'none', '--only-show-errors'
    )
}
