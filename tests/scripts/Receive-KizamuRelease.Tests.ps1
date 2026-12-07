#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-ReceivesReleaseAndRemovesContainer([string] $Root) {
    $commit = '0123456789abcdef0123456789abcdef01234567'
    $image = 'kizamu-release:local-test'
    $releaseTestFixture = ArrangeForTest-ReceivesReleaseAndRemovesContainer -Root $Root -Commit $commit -Image $image

    & $releaseTestFixture.ReceiveScript -Image $image -Commit $commit -OutputDirectory $releaseTestFixture.OutputDirectory

    Assert-ReceivedFileMatches $releaseTestFixture 'reference.zip'
    Assert-ReceivedFileMatches $releaseTestFixture 'release.json'
    if (($releaseTestFixture.DockerCalls -join ',') -cne 'create,cp,cp,rm') {
        throw "Docker の呼び出しは create,cp,cp,rm を期待しました。実際は $($releaseTestFixture.DockerCalls -join ',') です。"
    }
}

function ArrangeForTest-ReceivesReleaseAndRemovesContainer {
    param(
        [string] $Root,
        [string] $Commit,
        [string] $Image
    )

    $fixtureDirectory = Join-Path $Root 'release'
    $null = New-Item -ItemType Directory -Path $fixtureDirectory
    $referenceFile = Join-Path $fixtureDirectory 'reference.html'
    Set-Content -LiteralPath $referenceFile -Value '<h1>Kizamu reference</h1>'
    $referenceZip = Join-Path $fixtureDirectory 'reference.zip'
    Compress-Archive -LiteralPath $referenceFile -DestinationPath $referenceZip

    $manifest = @{
        commit = $Commit
        referenceSha256 = (Get-FileHash -LiteralPath $referenceZip -Algorithm SHA256).Hash.ToLowerInvariant()
        images = @{
            aspnetApi = 'kizamu-api@sha256:' + ('a' * 64)
            nodeApi = 'kizamu-node-api@sha256:' + ('b' * 64)
            blazor = 'kizamu-web@sha256:' + ('c' * 64)
            react = 'kizamu-react@sha256:' + ('d' * 64)
        }
    }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $fixtureDirectory 'release.json') -Encoding utf8

    Set-Alias -Name docker -Value Invoke-ReleaseTestDocker -Scope 1
    @{
        Image = $Image
        ContainerId = 'a' * 64
        FixtureDirectory = $fixtureDirectory
        ReceiveScript = Join-Path $PSScriptRoot '../../scripts/Receive-KizamuRelease.ps1'
        OutputDirectory = Join-Path $Root 'received'
        DockerCalls = [System.Collections.Generic.List[string]]::new()
    }
}

function Invoke-ReleaseTestDocker {
    $command = $args[0]
    $releaseTestFixture.DockerCalls.Add($command)
    $global:LASTEXITCODE = 0

    switch -Exact ($command) {
        'create' {
            if ($releaseTestFixture.Image -cnotin $args) {
                throw "Docker create に指定されたイメージが異なります。$args"
            }
            $releaseTestFixture.ContainerId
        }
        'cp' {
            $source = $args[1]
            $containerPrefix = "$($releaseTestFixture.ContainerId):/"
            $allowedSources = "${containerPrefix}reference.zip", "${containerPrefix}release.json"
            if ($source -cnotin $allowedSources) {
                throw "Docker cp に指定されたコピー元が異なります。$args"
            }
            Copy-Item -LiteralPath (Join-Path $releaseTestFixture.FixtureDirectory ($source.Substring($containerPrefix.Length))) -Destination $args[2]
        }
        'rm' {
            if ($releaseTestFixture.ContainerId -cnotin $args) {
                throw "Docker rm に指定されたコンテナーが異なります。$args"
            }
        }
        default {
            throw "想定外の Docker コマンドです。$args"
        }
    }
}

function Assert-ReceivedFileMatches([hashtable] $Release, [string] $FileName) {
    $expected = Get-FileHash -LiteralPath (Join-Path $Release.FixtureDirectory $FileName) -Algorithm SHA256
    $actual = Get-FileHash -LiteralPath (Join-Path $Release.OutputDirectory $FileName) -Algorithm SHA256
    if ($actual.Hash -cne $expected.Hash) {
        throw "受け取った $FileName の内容がコンテナー内のファイルと異なります。"
    }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "receive-kizamu-release-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
try {
    Test-ReceivesReleaseAndRemovesContainer $testDirectory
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

Write-Output '仕様書 ZIP とリリース情報を受け取り、一時コンテナーを削除します。'
