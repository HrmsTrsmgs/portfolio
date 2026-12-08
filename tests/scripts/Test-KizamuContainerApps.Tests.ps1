#Requires -Version 7.0
$ErrorActionPreference = 'Stop'

function Test-VerifiesDeployedReleaseBeforeCheckingPublicFrontends([string] $Root) {
    $fixture = Arrange-ReleaseVerification $Root

    & $fixture.VerifyScript -ReleaseDirectory $Root -RegistryName fixture -ResourceGroup fixture-group -AppNames $fixture.AppNames

    if ($fixture.SleepCalls -lt 1) {
        throw '配信中のイメージが切り替わるまでの再試行待機を期待しました。'
    }

    $expectedChecks = @(
        'GET https://release-web-dotnet.fixture.example/'
        'GET https://release-web-node.fixture.example/'
        'GET https://release-portal-dotnet.fixture.example/'
        'GET https://release-portal-node.fixture.example/'
        'HEALTH https://release-web-dotnet.fixture.example/api/health'
        'HEALTH https://release-web-node.fixture.example/api/health'
        'HEALTH https://release-portal-dotnet.fixture.example/api/health'
        'HEALTH https://release-portal-node.fixture.example/api/health'
    )
    Assert-SameChecks -Expected $expectedChecks -Actual $fixture.PublicChecks -Description '公開画面とヘルスチェックへのアクセス'
}

function Invoke-VerificationTestAz {
    $global:LASTEXITCODE = 0
    if ($args[0] -ceq 'acr' -and $args[1] -ceq 'show') {
        if ((Get-AzOptionValue $args @('--name', '-n')) -cne 'fixture') {
            throw '指定した ACR の参照を期待しました。'
        }
        'fixture.azurecr.io'
        return
    }

    $appName = Get-AzOptionValue $args @('--name', '-n')
    $group = Get-AzOptionValue $args @('--resource-group', '-g')
    if ($args[0] -cne 'containerapp' -or $group -cne 'fixture-group' -or
        -not $appName -or -not $fixture.Apps.ContainsKey($appName)) {
        throw '指定したグループにある Container App の参照を期待しました。'
    }

    $app = $fixture.Apps[$appName]
    if ($args[1] -ceq 'show') {
        if ($appName -ceq $fixture.AppNames.aspnetApi -and -not $fixture.ReportedApps.ContainsKey($appName)) {
            $app = $fixture.PreviousApp
        }

        $fixture.ReportedApps[$appName] = $app
        $app.Status | ConvertTo-Json -Compress
        return
    }
    if ($args[1] -ceq 'revision' -and $args[2] -ceq 'show') {
        $app = $fixture.ReportedApps[$appName]
        $revision = Get-AzOptionValue $args '--revision'
        if ($revision -cne $app.Status.ready) {
            throw "$appName に配信中のリビジョン $($app.Status.ready) の参照を期待しました。実際は $revision です。"
        }

        [void] $fixture.RevisionChecks.Add($revision)
        @{ active = $true; containers = @(@{ name = $appName; image = $app.Image }) } |
            ConvertTo-Json -Depth 3 -Compress
        return
    }

    throw 'Container App または配信中のリビジョンの参照を期待しました。'
}

function Get-AzOptionValue([string[]] $Arguments, [string[]] $OptionNames) {
    foreach ($optionName in $OptionNames) {
        $index = [Array]::IndexOf($Arguments, $optionName)
        if ($index -ge 0 -and $index + 1 -lt $Arguments.Count) {
            return $Arguments[$index + 1]
        }
    }
}

function Invoke-VerificationTestWebRequest {
    param([uri] $Uri)
    Assert-CheckedAllRevisions
    $fixture.PublicChecks.Add("GET $($Uri.AbsoluteUri)")
    @{ StatusCode = 200; Content = '<title>Kizamu</title>' }
}

function Invoke-VerificationTestRestMethod {
    param([uri] $Uri)
    Assert-CheckedAllRevisions
    $fixture.PublicChecks.Add("HEALTH $($Uri.AbsoluteUri)")
    @{ status = 'ok' }
}

function Invoke-VerificationTestSleep {
    $fixture.SleepCalls++
}

function Assert-CheckedAllRevisions {
    $expectedRevisions = @(
        $fixture.PreviousApp.Status.ready
        $fixture.Apps.Values | ForEach-Object { $_.Status.ready }
    )
    Assert-SameChecks -Expected $expectedRevisions -Actual $fixture.RevisionChecks -Description '公開確認に先立つ配信リビジョンの参照'
}

function Assert-SameChecks([string[]] $Expected, [string[]] $Actual, [string] $Description) {
    if ($Expected.Count -ne $Actual.Count -or (Compare-Object $Expected $Actual -CaseSensitive)) {
        throw "$Description として [$($Expected -join ', ')] を期待しました。実際は [$($Actual -join ', ')] です。"
    }
}

function Arrange-ReleaseVerification([string] $Root) {
    $images = @{
        aspnetApi = 'kizamu-api@sha256:' + ('a' * 64)
        nodeApi = 'kizamu-node-api@sha256:' + ('b' * 64)
        blazor = 'kizamu-web@sha256:' + ('c' * 64)
        react = 'kizamu-react@sha256:' + ('d' * 64)
    }
    $manifest = @{
        commit = '0123456789abcdef0123456789abcdef01234567'
        referenceSha256 = 'e' * 64
        images = $images
    }
    $manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Root 'release.json') -Encoding utf8

    $appNames = [ordered]@{
        aspnetApi = 'release-api-dotnet'
        nodeApi = 'release-api-node'
        blazorAspnet = 'release-web-dotnet'
        blazorNode = 'release-web-node'
        reactAspnet = 'release-portal-dotnet'
        reactNode = 'release-portal-node'
    }
    $apps = @{
        $appNames.aspnetApi = New-AppVerificationFixture $appNames.aspnetApi $images.aspnetApi
        $appNames.nodeApi = New-AppVerificationFixture $appNames.nodeApi $images.nodeApi
        $appNames.blazorAspnet = New-AppVerificationFixture $appNames.blazorAspnet $images.blazor -Public
        $appNames.blazorNode = New-AppVerificationFixture $appNames.blazorNode $images.blazor -Public
        $appNames.reactAspnet = New-AppVerificationFixture $appNames.reactAspnet $images.react -Public
        $appNames.reactNode = New-AppVerificationFixture $appNames.reactNode $images.react -Public
    }

    $previousImage = 'kizamu-api@sha256:' + ('f' * 64)
    Set-Alias -Name az -Value Invoke-VerificationTestAz -Scope 1
    Set-Alias -Name Invoke-WebRequest -Value Invoke-VerificationTestWebRequest -Scope 1
    Set-Alias -Name Invoke-RestMethod -Value Invoke-VerificationTestRestMethod -Scope 1
    Set-Alias -Name Start-Sleep -Value Invoke-VerificationTestSleep -Scope 1
    @{
        VerifyScript = Join-Path $PSScriptRoot '../../scripts/Test-KizamuContainerApps.ps1'
        AppNames = $appNames
        Apps = $apps
        PreviousApp = New-AppVerificationFixture $appNames.aspnetApi $previousImage -RevisionSuffix previous
        ReportedApps = @{}
        RevisionChecks = [System.Collections.Generic.HashSet[string]]::new()
        PublicChecks = [System.Collections.Generic.List[string]]::new()
        SleepCalls = 0
    }
}

function New-AppVerificationFixture([string] $AppName, [string] $Image, [switch] $Public, [string] $RevisionSuffix = 'release-ready') {
    $revision = "$AppName--$RevisionSuffix"
    @{
        Image = "fixture.azurecr.io/$Image"
        Status = @{
            mode = 'Single'
            latest = $revision
            ready = $revision
            fqdn = if ($Public) { "$AppName.fixture.example" }
            external = $Public.IsPresent
        }
    }
}

$testDirectory = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) "test-kizamu-container-apps-$([guid]::NewGuid().ToString('N'))")).FullName
try {
    Test-VerifiesDeployedReleaseBeforeCheckingPublicFrontends $testDirectory
} finally {
    $manifestPath = Join-Path $testDirectory 'release.json'
    if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
        Remove-Item -LiteralPath $manifestPath
    }
    [IO.Directory]::Delete($testDirectory)
}

Write-Output '配信中の6つのリビジョンを確認してから、4つの公開画面とヘルスチェックにアクセスします。'
