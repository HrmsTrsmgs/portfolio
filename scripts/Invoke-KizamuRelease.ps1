#Requires -Version 7.0
[CmdletBinding(DefaultParameterSetName = 'CustomDeployment')]
param(
    [Parameter(Mandatory)]
    [string] $RegistryName,
    [ValidatePattern('(?i)\A[0-9a-f]{40}\z')]
    [string] $Commit,
    [Parameter(Mandatory)]
    [string] $DocumentationSiteId,
    [Parameter(Mandatory)]
    [string] $OutputDirectory,
    [Parameter(Mandatory, ParameterSetName = 'CustomDeployment')]
    [string] $DeploymentScript,
    [Parameter(Mandatory, ParameterSetName = 'AzureDeployment')]
    [string] $ResourceGroup,
    [Parameter(Mandatory, ParameterSetName = 'AzureDeployment')]
    [System.Collections.IDictionary] $AppNames
)

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ParameterSetName -ceq 'CustomDeployment') {
    $deploymentScriptPath = (Resolve-Path -LiteralPath $DeploymentScript -ErrorAction Stop).Path
    if ([IO.Path]::GetExtension($deploymentScriptPath) -cne '.ps1' -or -not (Test-Path -LiteralPath $deploymentScriptPath -PathType Leaf)) {
        throw "PowerShell スクリプトの実ファイルを指定してください: $DeploymentScript"
    }
}

if ([string]::IsNullOrWhiteSpace($Commit)) {
    $commits = @(& (Join-Path $PSScriptRoot 'Find-LatestKizamuRelease.ps1') -RegistryName $RegistryName)
    if ($commits.Count -eq 0) {
        return
    }
    if ($commits.Count -ne 1 -or [string]$commits[0] -cnotmatch '\A[0-9a-fA-F]{40}\z') {
        throw 'リリース候補から単一の有効なコミットを取得できませんでした。'
    }
    $Commit = [string]$commits[0]
}

$fetchedDigests = @(& (Join-Path $PSScriptRoot 'Fetch-KizamuRelease.ps1') -RegistryName $RegistryName -Commit $Commit -DocumentationSiteId $DocumentationSiteId -OutputDirectory $OutputDirectory -PassThru)
if ($fetchedDigests.Count -eq 0) {
    return
}
if ($fetchedDigests.Count -ne 1 -or [string]$fetchedDigests[0] -cnotmatch '\Asha256:[0-9a-f]{64}\z') {
    throw '取得したリリースから単一の有効なダイジェストを受け取れませんでした。'
}
$digest = [string]$fetchedDigests[0]

& (Join-Path $PSScriptRoot 'Clear-PublishedKizamuRelease.ps1') -DocumentationSiteId $DocumentationSiteId
if ($PSCmdlet.ParameterSetName -ceq 'CustomDeployment') {
    & $deploymentScriptPath -ReleaseDirectory $OutputDirectory -Digest $digest
    if ($LASTEXITCODE -ne 0) {
        throw "リリースの配置と検証が終了コード $LASTEXITCODE で失敗しました。"
    }
} else {
    $containerAppsArguments = @{
        ReleaseDirectory = $OutputDirectory
        RegistryName = $RegistryName
        ResourceGroup = $ResourceGroup
        AppNames = $AppNames
    }
    & (Join-Path $PSScriptRoot 'Deploy-KizamuContainerApps.ps1') @containerAppsArguments
    & (Join-Path $PSScriptRoot 'Test-KizamuContainerApps.ps1') @containerAppsArguments
    & (Join-Path $PSScriptRoot 'Deploy-KizamuReference.ps1') -ReleaseDirectory $OutputDirectory -DocumentationSiteId $DocumentationSiteId -Digest $digest
}
& (Join-Path $PSScriptRoot 'Set-PublishedKizamuRelease.ps1') -DocumentationSiteId $DocumentationSiteId -Digest $digest
