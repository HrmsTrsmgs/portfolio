#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $ReleaseDirectory,
    [Parameter(Mandatory)][string] $RegistryName,
    [Parameter(Mandatory)][string] $ResourceGroup,
    [Parameter(Mandatory)][System.Collections.IDictionary] $AppNames
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'KizamuContainerApps.ps1')

$plan = @(Get-KizamuContainerAppPlan -ReleaseDirectory $ReleaseDirectory -RegistryName $RegistryName -AppNames $AppNames)
foreach ($app in $plan) {
    $null = Invoke-KizamuAzCommand -Arguments @(
        'containerapp', 'update', '--name', $app.AppName, '--resource-group', $ResourceGroup,
        '--container-name', $app.AppName, '--image', $app.Image, '--output', 'none', '--only-show-errors'
    )
}
