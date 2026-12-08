#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('(?i)\A/subscriptions/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/resourceGroups/[\p{L}\p{Nd}._()-]+/providers/Microsoft\.Web/staticSites/[A-Za-z0-9._-]+\z')]
    [string] $DocumentationSiteId,
    [Parameter(Mandatory)]
    [ValidatePattern('(?-i)\Asha256:[0-9a-f]{64}\z')]
    [string] $Digest
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'KizamuReleaseState.ps1')

$arguments = @(
    'tag', 'update',
    '--resource-id', $DocumentationSiteId,
    '--operation', 'Merge',
    '--tags', "$publishedKizamuReleaseDigestTag=$Digest",
    '--output', 'none',
    '--only-show-errors'
)
& az @arguments 2>$null

if ($LASTEXITCODE -ne 0) {
    throw "az tag update が終了コード $LASTEXITCODE で失敗しました。"
}
