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

$maxAttempts = 6
$retryDelaySeconds = 5

function Invoke-KizamuPublicCheck {
    param(
        [Parameter(Mandatory)][string] $Role,
        [Parameter(Mandatory)][uri] $Uri,
        [Parameter(Mandatory)][ValidateSet('Page', 'Health')][string] $Check
    )

    for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
        try {
            if ($Check -ceq 'Page') {
                $response = Invoke-WebRequest -Uri $Uri -TimeoutSec 60 -MaximumRedirection 0
                if ($response.StatusCode -ne 200 -or $response.Content -notmatch 'Kizamu') {
                    throw '応答が期待値と一致しません。'
                }
            } else {
                $response = Invoke-RestMethod -Uri $Uri -TimeoutSec 60 -MaximumRedirection 0
                if ($response.status -cne 'ok') {
                    throw '応答が期待値と一致しません。'
                }
            }
            return
        } catch {
            if ($attempt -eq $maxAttempts) {
                throw "Container App の役割 $Role の$Check 確認に失敗しました。"
            }
            Start-Sleep -Seconds $retryDelaySeconds
        }
    }
}

$plan = @(Get-KizamuContainerAppPlan -ReleaseDirectory $ReleaseDirectory -RegistryName $RegistryName -AppNames $AppNames)
$publicApps = [System.Collections.Generic.List[object]]::new()

foreach ($app in $plan) {
    $verified = $false
    for ($attempt = 1; $attempt -le $maxAttempts -and -not $verified; $attempt++) {
        try {
            $statusOutput = Invoke-KizamuAzCommand -Arguments @(
                'containerapp', 'show', '--name', $app.AppName, '--resource-group', $ResourceGroup,
                '--query', "{mode:properties.configuration.activeRevisionsMode,latest:properties.latestRevisionName,ready:properties.latestReadyRevisionName,fqdn:properties.configuration.ingress.fqdn,external:properties.configuration.ingress.external}", '-o', 'json', '--only-show-errors'
            )
            $status = ($statusOutput -join "`n") | ConvertFrom-Json -AsHashtable
            if ($status.mode -cne 'Single' -or [string]::IsNullOrWhiteSpace([string]$status.ready) -or $status.latest -cne $status.ready) {
                throw "Container App の役割 $($app.Role) の最新リビジョンが準備できていません。"
            }

            $revisionOutput = Invoke-KizamuAzCommand -Arguments @(
                'containerapp', 'revision', 'show', '--name', $app.AppName, '--resource-group', $ResourceGroup,
                '--revision', $status.ready,
                '--query', '{active:properties.active,containers:properties.template.containers[].{name:name,image:image}}', '-o', 'json', '--only-show-errors'
            )
            $revision = ($revisionOutput -join "`n") | ConvertFrom-Json -AsHashtable
            $container = @($revision.containers | Where-Object { $_.name -ceq $app.AppName })
            if ($revision.active -ne $true -or $container.Count -ne 1 -or $container[0].image -cne $app.Image) {
                throw "Container App の役割 $($app.Role) の配信イメージがリリース情報と一致しません。"
            }

            if ($app.IsPublic) {
                $fqdn = [string]$status.fqdn
                if ($status.external -ne $true -or -not (Test-KizamuDnsHostName -HostName $fqdn)) {
                    throw "Container App の役割 $($app.Role) の公開URLが不正です。"
                }
                $publicApps.Add([pscustomobject]@{ Role = $app.Role; Fqdn = $fqdn })
            }
            $verified = $true
        } catch {
            if ($attempt -eq $maxAttempts) { throw }
            Start-Sleep -Seconds $retryDelaySeconds
        }
    }
}

foreach ($publicApp in $publicApps) {
    $baseUri = [uri]"https://$($publicApp.Fqdn)/"
    Invoke-KizamuPublicCheck -Role $publicApp.Role -Uri $baseUri -Check Page
    Invoke-KizamuPublicCheck -Role $publicApp.Role -Uri ([uri]::new($baseUri, 'api/health')) -Check Health
}

Write-Output '配信中の6つのリビジョン、4つの公開画面とヘルスチェックを確認しました。'
