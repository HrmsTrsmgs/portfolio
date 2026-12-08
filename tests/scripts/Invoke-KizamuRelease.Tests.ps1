#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-PublishesLatestReleaseBeforeRecordingFetchedDigest([string] $Root) {
    $commit = '0123456789abcdef0123456789abcdef01234567'
    $digest = 'sha256:' + ('a' * 64)
    $documentationSiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/fixture-docs'
    $releaseOrderTestFixture = Arrange-ReleaseOrderTest -Root $Root -Commit $commit -Digest $digest
    $deploymentScript = ArrangeForTest-PublishesLatestReleaseBeforeRecordingFetchedDigest -Root $Root
    $outputDirectory = $releaseOrderTestFixture.OutputDirectory

    & $releaseOrderTestFixture.InvokeScript -RegistryName testregistry -DocumentationSiteId $documentationSiteId `
        -OutputDirectory $outputDirectory -DeploymentScript $deploymentScript

    $image = "fixture.azurecr.io/kizamu-release@$digest"
    $expectedOperations = @(
        "pull $image"
        "receive $image $commit $outputDirectory"
        "Delete $documentationSiteId kizamuReleaseDigest"
        "deploy-and-verify $outputDirectory $digest"
        "Merge $documentationSiteId kizamuReleaseDigest=$digest"
    )
    if (($releaseOrderTestFixture.Operations -join "`n") -cne ($expectedOperations -join "`n")) {
        throw 'リリースの取得、公開済みタグの削除、配置と検証、取得したダイジェストの記録が期待する順序または引数と異なります。'
    }
}

function ArrangeForTest-PublishesLatestReleaseBeforeRecordingFetchedDigest([string] $Root) {
    $deploymentFixture = @'
param([string] $ReleaseDirectory, [string] $Digest)

if (-not (Test-Path -LiteralPath $ReleaseDirectory -PathType Container)) {
    throw '配置するリリースが受領されていません。'
}
$releaseOrderTestFixture.Operations.Add("deploy-and-verify $ReleaseDirectory $Digest")
'@
    $deploymentScript = Join-Path $Root 'Deploy-Fixture.ps1'
    Set-Content -LiteralPath $deploymentScript -Value $deploymentFixture -Encoding utf8
    $deploymentScript
}

function Test-PublishesAzureReleaseBeforeRecordingFetchedDigest([string] $Root) {
    $commit = '0123456789abcdef0123456789abcdef01234567'
    $digest = 'sha256:' + ('a' * 64)
    $documentationSiteId = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/fixture/providers/Microsoft.Web/staticSites/fixture-docs'
    $registryName = 'testregistry'
    $resourceGroup = 'fixture-group'
    $appNames = [ordered]@{
        reactNode = 'fixture-portal-node'
        reactAspnet = 'fixture-portal-dotnet'
        blazorNode = 'fixture-web-node'
        blazorAspnet = 'fixture-web-dotnet'
        nodeApi = 'fixture-api-node'
        aspnetApi = 'fixture-api-dotnet'
    }
    $releaseOrderTestFixture = Arrange-ReleaseOrderTest -Root $Root -Commit $commit -Digest $digest
    ArrangeForTest-PublishesAzureReleaseBeforeRecordingFetchedDigest -ScriptsDirectory (Split-Path -Parent $releaseOrderTestFixture.InvokeScript)
    $outputDirectory = $releaseOrderTestFixture.OutputDirectory

    & $releaseOrderTestFixture.InvokeScript -RegistryName $registryName -DocumentationSiteId $documentationSiteId `
        -OutputDirectory $outputDirectory -ResourceGroup $resourceGroup -AppNames $appNames -Commit $commit

    $image = "fixture.azurecr.io/kizamu-release@$digest"
    $appArguments = "$outputDirectory $registryName $resourceGroup $(Format-ReleaseOrderTestAppNames $appNames)"
    $expectedOperations = @(
        "pull $image"
        "receive $image $commit $outputDirectory"
        "Delete $documentationSiteId kizamuReleaseDigest"
        "Deploy-KizamuContainerApps $appArguments"
        "Test-KizamuContainerApps $appArguments"
        "Deploy-KizamuReference $outputDirectory $documentationSiteId $digest"
        "Merge $documentationSiteId kizamuReleaseDigest=$digest"
    )
    if (($releaseOrderTestFixture.Operations -join "`n") -cne ($expectedOperations -join "`n")) {
        throw 'Azure のアプリ配置、公開経路の検証、仕様書の配置と検証、取得したダイジェストの記録が期待する順序または引数と異なります。'
    }
}

function ArrangeForTest-PublishesAzureReleaseBeforeRecordingFetchedDigest([string] $ScriptsDirectory) {
    $containerAppsFixture = @'
param([string] $ReleaseDirectory, [string] $RegistryName, [string] $ResourceGroup, [System.Collections.IDictionary] $AppNames)

$operation = [IO.Path]::GetFileNameWithoutExtension($PSCommandPath)
$releaseOrderTestFixture.Operations.Add("$operation $ReleaseDirectory $RegistryName $ResourceGroup $(Format-ReleaseOrderTestAppNames $AppNames)")
'@
    Set-Content -LiteralPath (Join-Path $ScriptsDirectory 'Deploy-KizamuContainerApps.ps1') -Value $containerAppsFixture -Encoding utf8
    Set-Content -LiteralPath (Join-Path $ScriptsDirectory 'Test-KizamuContainerApps.ps1') -Value $containerAppsFixture -Encoding utf8

    $referenceFixture = @'
param([string] $ReleaseDirectory, [string] $DocumentationSiteId, [string] $Digest)

$releaseOrderTestFixture.Operations.Add("Deploy-KizamuReference $ReleaseDirectory $DocumentationSiteId $Digest")
'@
    Set-Content -LiteralPath (Join-Path $ScriptsDirectory 'Deploy-KizamuReference.ps1') -Value $referenceFixture -Encoding utf8
}

function Format-ReleaseOrderTestAppNames([System.Collections.IDictionary] $AppNames) {
    $entries = $AppNames.GetEnumerator() | Sort-Object Key | ForEach-Object { "$($_.Key)=$($_.Value)" }
    $entries -join ','
}

function Arrange-ReleaseOrderTest([string] $Root, [string] $Commit, [string] $Digest) {
    $scriptsDirectory = Join-Path $Root 'scripts'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../../scripts') -Destination $scriptsDirectory -Recurse

    $receiveFixture = @'
param([string] $Image, [string] $Commit, [string] $OutputDirectory)

$null = New-Item -ItemType Directory -Path $OutputDirectory
$releaseOrderTestFixture.Operations.Add("receive $Image $Commit $OutputDirectory")
# 受領後にコミットタグが別のイメージを指す状況を再現する。
$releaseOrderTestFixture.RegistryDigest = 'sha256:' + ('c' * 64)
'@
    Set-Content -LiteralPath (Join-Path $scriptsDirectory 'Receive-KizamuRelease.ps1') -Value $receiveFixture -Encoding utf8

    Set-Alias -Name az -Value Invoke-ReleaseOrderTestAz -Scope 1
    Set-Alias -Name docker -Value Invoke-ReleaseOrderTestDocker -Scope 1

    @{
        InvokeScript = Join-Path $scriptsDirectory 'Invoke-KizamuRelease.ps1'
        OutputDirectory = Join-Path $Root 'received'
        Commit = $Commit
        RegistryDigest = $Digest
        Operations = [System.Collections.Generic.List[string]]::new()
    }
}

function Invoke-ReleaseOrderTestAz {
    $global:LASTEXITCODE = 0

    switch -Exact ($args[0..2] -join ' ') {
        'acr repository list' { 'kizamu-release' }
        'acr repository show-tags' { $releaseOrderTestFixture.Commit }
        'acr repository show' { $releaseOrderTestFixture.RegistryDigest }
        'acr show --name' { 'fixture.azurecr.io' }
        'acr login --name' {}
        'resource show --ids' { 'sha256:' + ('b' * 64) }
        'tag update --resource-id' {
            $operation = $args[[Array]::IndexOf($args, '--operation') + 1]
            $resource = $args[[Array]::IndexOf($args, '--resource-id') + 1]
            $tag = $args[[Array]::IndexOf($args, '--tags') + 1]
            $releaseOrderTestFixture.Operations.Add("$operation $resource $tag")
        }
        default { throw '想定外の Azure CLI コマンドです。' }
    }
}

function Invoke-ReleaseOrderTestDocker {
    if ($args[0] -cne 'pull') {
        throw '想定外の Docker コマンドです。'
    }
    $releaseOrderTestFixture.Operations.Add("pull $($args[1])")
    $global:LASTEXITCODE = 0
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "invoke-kizamu-release-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
try {
    Test-PublishesLatestReleaseBeforeRecordingFetchedDigest $testDirectory
    $azureTestDirectory = Join-Path $testDirectory 'azure'
    $null = New-Item -ItemType Directory -Path $azureTestDirectory
    Test-PublishesAzureReleaseBeforeRecordingFetchedDigest $azureTestDirectory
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

Write-Output '最新リリースを取得し、配置と検証を終えてから取得したダイジェストを記録します。'
