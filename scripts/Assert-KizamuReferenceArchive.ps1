#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [System.Collections.IDictionary] $Manifest,
    [Parameter(Mandatory)]
    [string] $ReferencePath
)

$ErrorActionPreference = 'Stop'

$expectedHash = $Manifest['referenceSha256']
if ($expectedHash -isnot [string] -or $expectedHash -cnotmatch '\A[0-9a-f]{64}\z') {
    throw 'リリース情報の referenceSha256 が不正です。'
}
$actualHash = (Get-FileHash -LiteralPath $ReferencePath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualHash -cne $expectedHash) {
    throw '仕様書 ZIP の SHA-256 がリリース情報と一致しません。'
}
