#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $DocumentationSiteId,
    [Parameter(Mandatory)]
    [ValidatePattern('(?-i)\Asha256:[0-9a-f]{64}\z')]
    [string] $Digest
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'KizamuReleaseState.ps1')

Update-PublishedKizamuReleaseDigestTag -DocumentationSiteId $DocumentationSiteId -Operation Merge -Tag "$publishedKizamuReleaseDigestTag=$Digest"
