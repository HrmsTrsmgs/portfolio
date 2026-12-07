#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $RegistryName
)

$ErrorActionPreference = 'Stop'
$repositoryName = 'kizamu-release'

$repositories = @(& az acr repository list --name $RegistryName --query "[?@ == '$repositoryName']" -o tsv 2>$null)
if ($LASTEXITCODE -ne 0) {
    throw "az acr repository list が終了コード $LASTEXITCODE で失敗しました。"
}
if ($repositoryName -cnotin $repositories) {
    return
}

$tags = @(& az acr repository show-tags --name $RegistryName --repository $repositoryName --orderby time_desc -o tsv 2>$null)
if ($LASTEXITCODE -ne 0) {
    throw "az acr repository show-tags が終了コード $LASTEXITCODE で失敗しました。"
}

foreach ($tag in $tags) {
    if ([string]$tag -cmatch '\A[0-9a-fA-F]{40}\z') {
        [string]$tag
        return
    }
}
