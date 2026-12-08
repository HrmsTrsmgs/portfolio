#Requires -Version 7.0

function Publish-StaticWebAppContent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string] $SiteId,
        [Parameter(Mandatory)][string] $ContentDirectory
    )

    $ErrorActionPreference = 'Stop'

    function Invoke-AzureChecked {
        param([Parameter(Mandatory)][string[]] $Arguments)

        $output = & az @Arguments 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw "az $($Arguments[0]) が終了コード $LASTEXITCODE で失敗しました。"
        }
        $output
    }

    if (-not (Test-Path -LiteralPath $ContentDirectory -PathType Container)) {
        throw '配備するコンテンツディレクトリがありません。'
    }
    $contentPath = (Resolve-Path -LiteralPath $ContentDirectory).Path
    $resourceJson = Invoke-AzureChecked -Arguments @(
        'resource', 'show', '--ids', $SiteId,
        '--query', '{id:id,type:type,hostname:properties.defaultHostname}', '-o', 'json'
    )
    $resource = $resourceJson | ConvertFrom-Json -AsHashtable -NoEnumerate
    if ($resource -isnot [System.Collections.IDictionary] -or
        $resource['type'] -ine 'Microsoft.Web/staticSites' -or
        $resource['id'] -isnot [string] -or
        $resource['id'] -ine $SiteId -or
        $resource['id'] -inotmatch '\A/subscriptions/[^/?#]+/resourceGroups/[^/?#]+/providers/Microsoft\.Web/staticSites/[^/?#]+\z' -or
        $resource['hostname'] -isnot [string] -or
        [uri]::CheckHostName($resource['hostname']) -ne [UriHostNameType]::Dns) {
        throw '指定したリソースが Static Web App ではないか、ホスト名がありません。'
    }

    $listSecretsUri = "https://management.azure.com$($resource['id'])/listSecrets?api-version=2024-11-01"
    $tokenOutput = Invoke-AzureChecked -Arguments @(
        'rest', '--method', 'post', '--url', $listSecretsUri,
        '--query', 'properties.apiKey', '-o', 'tsv'
    )
    $tokens = @($tokenOutput | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($tokens.Count -ne 1) {
        throw 'デプロイトークンを1件取得できませんでした。'
    }

    $repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
    $previousToken = $env:SWA_CLI_DEPLOYMENT_TOKEN
    try {
        $env:SWA_CLI_DEPLOYMENT_TOKEN = [string]$tokens[0]
        $npmArguments = @('--prefix', $repository, 'exec', '--no-yes', '--', 'swa', 'deploy', $contentPath, '--env', 'production')
        $null = & npm @npmArguments 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw "npm exec swa deploy が終了コード $LASTEXITCODE で失敗しました。"
        }
    } finally {
        $env:SWA_CLI_DEPLOYMENT_TOKEN = $previousToken
    }

    [uri]"https://$($resource['hostname'])"
}
