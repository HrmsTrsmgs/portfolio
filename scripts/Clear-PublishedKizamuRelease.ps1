#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $DocumentationSiteId
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'KizamuReleaseState.ps1')

Update-PublishedKizamuReleaseDigestTag -DocumentationSiteId $DocumentationSiteId -Operation Delete -Tag $publishedKizamuReleaseDigestTag
