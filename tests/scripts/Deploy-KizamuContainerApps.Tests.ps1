#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-DeploysReleaseImagesToTheConfiguredAppsInOrder([string] $Root) {
    $registryName = 'releaseregistry'
    $resourceGroup = 'release-group'
    $appNames = New-TestAppNames
    $images = New-TestReleaseImages
    $deploymentFixture = Arrange-Deployment -Root $Root -Images $images

    & $deploymentFixture.DeployScript -ReleaseDirectory $Root -RegistryName $registryName -ResourceGroup $resourceGroup -AppNames $appNames

    if ($deploymentFixture.RegistryLookups.Count -ne 1 -or $deploymentFixture.RegistryLookups[0] -cne $registryName) {
        throw "ACR $registryName のログインサーバーを1回取得することを期待しました。実際は [$($deploymentFixture.RegistryLookups -join ', ')] です。"
    }
    $expectedApps = @(
        @{ Name = $appNames.aspnetApi; Image = $images.aspnetApi }
        @{ Name = $appNames.nodeApi; Image = $images.nodeApi }
        @{ Name = $appNames.blazorAspnet; Image = $images.blazor }
        @{ Name = $appNames.blazorNode; Image = $images.blazor }
        @{ Name = $appNames.reactAspnet; Image = $images.react }
        @{ Name = $appNames.reactNode; Image = $images.react }
    )
    Assert-AppUpdates -ExpectedApps $expectedApps -ResourceGroup $resourceGroup -Deployment $deploymentFixture
}

function Test-RejectsAnUnexpectedKeysEntryBeforeCallingAzure([string] $Root) {
    $appNames = New-TestAppNames
    $appNames['Keys'] = @($appNames.Keys)
    $deploymentFixture = Arrange-Deployment -Root $Root -Images (New-TestReleaseImages)

    $failure = $null
    try {
        & $deploymentFixture.DeployScript -ReleaseDirectory $Root -RegistryName releaseregistry -ResourceGroup release-group -AppNames $appNames
    } catch {
        $failure = $_.Exception.Message
    }

    if ($failure -cne 'AppNames には6つの Container App 役割を指定してください。' -or
        $deploymentFixture.RegistryLookups.Count -ne 0 -or $deploymentFixture.AppUpdates.Count -ne 0) {
        throw '余分な Keys のある AppNames は Azure CLI を呼ぶ前に拒否する必要があります。'
    }
}

function New-TestAppNames {
    [ordered]@{
        reactNode = 'release-portal-node'
        reactAspnet = 'release-portal-dotnet'
        blazorNode = 'release-web-node'
        blazorAspnet = 'release-web-dotnet'
        nodeApi = 'release-api-node'
        aspnetApi = 'release-api-dotnet'
    }
}

function New-TestReleaseImages {
    @{
        aspnetApi = 'kizamu-api@sha256:' + ('a' * 64)
        nodeApi = 'kizamu-node-api@sha256:' + ('b' * 64)
        blazor = 'kizamu-web@sha256:' + ('c' * 64)
        react = 'kizamu-react@sha256:' + ('d' * 64)
    }
}

function Arrange-Deployment {
    param(
        [string] $Root,
        [hashtable] $Images
    )

    $manifest = @{
        commit = '0123456789abcdef0123456789abcdef01234567'
        referenceSha256 = 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee'
        images = $Images
    }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Root 'release.json') -Encoding utf8

    Set-Alias -Name az -Value Invoke-DeploymentTestAz -Scope 1
    @{
        DeployScript = Join-Path $PSScriptRoot '../../scripts/Deploy-KizamuContainerApps.ps1'
        LoginServer = 'fixture.azurecr.io'
        RegistryLookups = [System.Collections.Generic.List[string]]::new()
        AppUpdates = [System.Collections.Generic.List[hashtable]]::new()
    }
}

function Invoke-DeploymentTestAz {
    $global:LASTEXITCODE = 0
    if ($args[0] -ceq 'acr' -and $args[1] -ceq 'show') {
        if ((Get-AzOptionValue $args '--query') -cne 'loginServer') {
            throw 'ACR の loginServer を取得することを期待しました。'
        }
        $deploymentFixture.RegistryLookups.Add((Get-AzOptionValue $args @('--name', '-n')))
        $deploymentFixture.LoginServer
        return
    }
    if ($args[0] -ceq 'containerapp' -and $args[1] -ceq 'update') {
        $deploymentFixture.AppUpdates.Add(@{
            Name = Get-AzOptionValue $args @('--name', '-n')
            ResourceGroup = Get-AzOptionValue $args @('--resource-group', '-g')
            ContainerName = Get-AzOptionValue $args '--container-name'
            Image = Get-AzOptionValue $args '--image'
        })
        return
    }

    throw "想定外の Azure CLI コマンドです。$(ConvertTo-Json -InputObject $args -Compress)"
}

function Get-AzOptionValue([string[]] $Arguments, [string[]] $OptionNames) {
    foreach ($optionName in $OptionNames) {
        $index = [Array]::IndexOf($Arguments, $optionName)
        if ($index -ge 0 -and $index + 1 -lt $Arguments.Count) {
            return $Arguments[$index + 1]
        }
    }
}

function Assert-AppUpdates([hashtable[]] $ExpectedApps, [string] $ResourceGroup, [hashtable] $Deployment) {
    $appUpdates = $Deployment.AppUpdates
    if ($appUpdates.Count -ne $ExpectedApps.Count) {
        throw "Container App の更新を $($ExpectedApps.Count) 件期待しました。実際は $($appUpdates.Count) 件です。"
    }
    for ($index = 0; $index -lt $ExpectedApps.Count; $index++) {
        $expectedApp = $ExpectedApps[$index]
        $actual = $appUpdates[$index]
        $expectedImage = "$($Deployment.LoginServer)/$($expectedApp.Image)"
        if ($actual.Name -cne $expectedApp.Name -or
            $actual.ResourceGroup -cne $ResourceGroup -or
            $actual.ContainerName -cne $expectedApp.Name -or
            $actual.Image -cne $expectedImage) {
            $actualUpdate = ConvertTo-Json -InputObject $actual -Compress
            throw "更新 $($index + 1) 件目はグループ $ResourceGroup の App とコンテナー $($expectedApp.Name) に $expectedImage を期待しました。実際は $actualUpdate です。"
        }
    }
}

$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testDirectory = Join-Path $tempRoot "deploy-kizamu-container-apps-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path $testDirectory
try {
    Test-DeploysReleaseImagesToTheConfiguredAppsInOrder $testDirectory
    Test-RejectsAnUnexpectedKeysEntryBeforeCallingAzure $testDirectory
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

Write-Output '設定した6つの Container App をリリースのイメージダイジェストで順に更新します。'
