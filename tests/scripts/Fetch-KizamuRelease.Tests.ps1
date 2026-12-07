#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-FetchesReleaseByDigestWithTemporaryDockerConfig([string] $Root) {
    $commit = '0123456789abcdef0123456789abcdef01234567'
    $digest = 'sha256:' + ('a' * 64)
    $image = "fixture.azurecr.io/kizamu-release@$digest"
    $releaseFetchFixture = ArrangeForTest-FetchesReleaseByDigestWithTemporaryDockerConfig -Root $Root -Digest $digest
    $previousDockerConfig = $env:DOCKER_CONFIG
    $env:DOCKER_CONFIG = $releaseFetchFixture.OriginalDockerConfig

    try {
        & $releaseFetchFixture.FetchScript -RegistryName testregistry -Commit $commit -OutputDirectory $releaseFetchFixture.OutputDirectory

        $expectedCalls = @(
            @('az', 'acr', 'show', '--name', 'testregistry', '--query', 'loginServer', '-o', 'tsv'),
            @('az', 'acr', 'repository', 'show', '--name', 'testregistry', '--image', "kizamu-release:$commit", '--query', 'digest', '-o', 'tsv'),
            @('az', 'acr', 'login', '--name', 'testregistry'),
            @('docker', 'pull', $image),
            @('receive', '-Image', $image, '-Commit', $commit, '-OutputDirectory', $releaseFetchFixture.OutputDirectory)
        )
        $actualCalls = @(foreach ($call in $releaseFetchFixture.Calls) { ,$call.Arguments })
        if ((ConvertTo-Json -InputObject $actualCalls -Compress) -cne (ConvertTo-Json -InputObject $expectedCalls -Compress)) {
            throw 'ACR からリリースを受け取る呼び出しの順序または引数が期待と異なります。'
        }

        Assert-TemporaryDockerConfig $releaseFetchFixture
    } finally {
        $env:DOCKER_CONFIG = $previousDockerConfig
    }
}

function ArrangeForTest-FetchesReleaseByDigestWithTemporaryDockerConfig([string] $Root, [string] $Digest) {
    $scriptsDirectory = Join-Path $Root 'scripts'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../../scripts') -Destination $scriptsDirectory -Recurse

    $receiveStub = @'
param([string] $Image, [string] $Commit, [string] $OutputDirectory)

Add-FetchTestCall -Operation 'receive' -Arguments @('receive', '-Image', $Image, '-Commit', $Commit, '-OutputDirectory', $OutputDirectory)
'@
    Set-Content -LiteralPath (Join-Path $scriptsDirectory 'Receive-KizamuRelease.ps1') -Value $receiveStub -Encoding utf8

    $originalDockerConfig = Join-Path $Root 'original-docker-config'
    $null = New-Item -ItemType Directory -Path $originalDockerConfig
    Set-Alias -Name az -Value Invoke-FetchTestAz -Scope 1
    Set-Alias -Name docker -Value Invoke-FetchTestDocker -Scope 1

    @{
        Digest = $Digest
        FetchScript = Join-Path $scriptsDirectory 'Fetch-KizamuRelease.ps1'
        OutputDirectory = Join-Path $Root 'received'
        OriginalDockerConfig = $originalDockerConfig
        Calls = [System.Collections.Generic.List[pscustomobject]]::new()
    }
}

function Invoke-FetchTestAz {
    $azArguments = @($args -cne '--only-show-errors')
    Add-FetchTestCall -Operation $azArguments[1] -Arguments (@('az') + $azArguments)
    $global:LASTEXITCODE = 0

    switch -Exact ($azArguments[1]) {
        'show' { 'fixture.azurecr.io' }
        'repository' { $releaseFetchFixture.Digest }
        'login' {}
        default { throw "想定外の Azure CLI コマンドです。$azArguments" }
    }
}

function Invoke-FetchTestDocker {
    Add-FetchTestCall -Operation $args[0] -Arguments (@('docker') + $args)
    $global:LASTEXITCODE = 0
}

function Add-FetchTestCall([string] $Operation, [object[]] $Arguments) {
    $releaseFetchFixture.Calls.Add([pscustomobject]@{
        Operation = $Operation
        Arguments = $Arguments
        DockerConfig = $env:DOCKER_CONFIG
        DockerConfigExists = $env:DOCKER_CONFIG -and (Test-Path -LiteralPath $env:DOCKER_CONFIG -PathType Container)
    })
}

function Assert-TemporaryDockerConfig([hashtable] $Fixture) {
    $authenticatedCalls = @($Fixture.Calls | Where-Object { $_.Operation -cin @('login', 'pull', 'receive') })
    $temporaryDockerConfig = $authenticatedCalls[0].DockerConfig
    if ([string]::IsNullOrWhiteSpace($temporaryDockerConfig) -or $temporaryDockerConfig -eq $Fixture.OriginalDockerConfig) {
        throw 'ACR のログインに一時 DOCKER_CONFIG が使われませんでした。'
    }

    foreach ($call in $authenticatedCalls) {
        if ($call.DockerConfig -cne $temporaryDockerConfig -or -not $call.DockerConfigExists) {
            throw 'ACR のログイン、pull、リリース受け取りで同じ一時 DOCKER_CONFIG ディレクトリを使う必要があります。'
        }
    }

    if ($env:DOCKER_CONFIG -cne $Fixture.OriginalDockerConfig) {
        throw '取得後に DOCKER_CONFIG が復元されませんでした。'
    }

    if (Test-Path -LiteralPath $temporaryDockerConfig) {
        throw '取得後に一時 DOCKER_CONFIG が削除されませんでした。'
    }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "fetch-kizamu-release-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
try {
    Test-FetchesReleaseByDigestWithTemporaryDockerConfig $testDirectory
} finally {
    $directory = Get-Item -LiteralPath $testDirectory
    if (
        $directory.FullName -cne $testDirectory -or
        ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)
    ) {
        throw '削除対象がテスト専用の一時ディレクトリであることを確認できませんでした。'
    }
    Remove-Item -LiteralPath $directory.FullName -Recurse -Force
}

Write-Output 'ダイジェストで指定したリリースを受け取り、一時 DOCKER_CONFIG を削除します。'
