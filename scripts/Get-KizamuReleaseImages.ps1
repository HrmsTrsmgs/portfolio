#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [System.Collections.IDictionary] $Manifest
)

$ErrorActionPreference = 'Stop'

$imageReferences = [ordered]@{
    aspnetApi = 'kizamu-api'
    nodeApi = 'kizamu-node-api'
    blazor = 'kizamu-web'
    react = 'kizamu-react'
}
$images = $Manifest['images']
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

$images
