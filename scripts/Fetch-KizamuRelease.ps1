#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $RegistryName,
    [Parameter(Mandatory)]
    [ValidatePattern('\A[0-9a-fA-F]{40}\z')]
    [string] $Commit,
    [Parameter(Mandatory)]
    [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'

function Invoke-CheckedCommand {
    param(
        [Parameter(Mandatory)][string] $Command,
        [Parameter(Mandatory)][string[]] $Arguments
    )

    $output = & $Command @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw "$Command $($Arguments[0]) が終了コード $LASTEXITCODE で失敗しました。"
    }
    $output
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$temporaryDockerConfig = Join-Path $tempRoot "fetch-kizamu-release-$([guid]::NewGuid().ToString('N'))"
$previousDockerEnvironment = @{}
foreach ($name in @('DOCKER_CONFIG', 'DOCKER_AUTH_CONFIG', 'DOCKER_COMMAND')) {
    $previousDockerEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
$dockerEnvironmentSet = $false

try {
    $null = [IO.Directory]::CreateDirectory($temporaryDockerConfig)
    if ($IsLinux) {
        & chmod 700 $temporaryDockerConfig 2>$null
        if ($LASTEXITCODE -ne 0) {
            throw '一時 Docker 設定ディレクトリのアクセス権を設定できませんでした。'
        }
    }

    $loginServerValues = @(Invoke-CheckedCommand -Command 'az' -Arguments @(
        'acr', 'show', '--name', $RegistryName, '--query', 'loginServer', '-o', 'tsv', '--only-show-errors'
    ))
    $digestValues = @(Invoke-CheckedCommand -Command 'az' -Arguments @(
        'acr', 'repository', 'show', '--name', $RegistryName, '--image', "kizamu-release:$Commit", '--query', 'digest', '-o', 'tsv', '--only-show-errors'
    ))
    if ($loginServerValues.Count -ne 1 -or $digestValues.Count -ne 1) {
        throw 'Azure Container Registry から単一のイメージ参照を取得できませんでした。'
    }

    $loginServer = [string]$loginServerValues[0]
    $digest = [string]$digestValues[0]
    $hostPattern = '\A(?=.{1,253}\z)[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\z'
    if ($loginServer -cnotmatch $hostPattern -or $digest -cnotmatch '\Asha256:[0-9a-f]{64}\z') {
        throw 'Azure Container Registry から有効なイメージ参照を取得できませんでした。'
    }

    $config = [ordered]@{
        auths = [ordered]@{
            $loginServer = [ordered]@{}
        }
    }
    [IO.File]::WriteAllText(
        (Join-Path $temporaryDockerConfig 'config.json'),
        (ConvertTo-Json -InputObject $config -Depth 4),
        [System.Text.UTF8Encoding]::new($false)
    )

    $env:DOCKER_CONFIG = $temporaryDockerConfig
    Remove-Item Env:DOCKER_AUTH_CONFIG, Env:DOCKER_COMMAND -ErrorAction SilentlyContinue
    $dockerEnvironmentSet = $true

    Invoke-CheckedCommand -Command 'az' -Arguments @('acr', 'login', '--name', $RegistryName) | Out-Null
    $image = "$loginServer/kizamu-release@$digest"
    Invoke-CheckedCommand -Command 'docker' -Arguments @('pull', $image) | Out-Null
    & (Join-Path $PSScriptRoot 'Receive-KizamuRelease.ps1') -Image $image -Commit $Commit -OutputDirectory $OutputDirectory
} finally {
    if ($dockerEnvironmentSet) {
        foreach ($name in $previousDockerEnvironment.Keys) {
            [Environment]::SetEnvironmentVariable($name, $previousDockerEnvironment[$name], 'Process')
        }
    }

    if (Test-Path -LiteralPath $temporaryDockerConfig) {
        $directory = Get-Item -LiteralPath $temporaryDockerConfig
        $expectedName = [IO.Path]::GetFileName($temporaryDockerConfig)
        if (
            $directory.FullName -cne $temporaryDockerConfig -or
            [IO.Path]::GetFullPath($directory.Parent.FullName) -cne [IO.Path]::TrimEndingDirectorySeparator($tempRoot) -or
            $directory.Name -cnotmatch '\Afetch-kizamu-release-[0-9a-f]{32}\z' -or
            $directory.Name -cne $expectedName -or
            ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)
        ) {
            throw '削除対象がこの実行で作成した一時ディレクトリであることを確認できませんでした。'
        }
        Remove-Item -LiteralPath $directory.FullName -Recurse -Force
    }
}
