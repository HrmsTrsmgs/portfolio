$publishedKizamuReleaseDigestTag = 'kizamuReleaseDigest'

function Update-PublishedKizamuReleaseDigestTag {
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('(?i)\A/subscriptions/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/resourceGroups/[\p{L}\p{Nd}._()-]+/providers/Microsoft\.Web/staticSites/[A-Za-z0-9._-]+\z')]
        [string] $DocumentationSiteId,
        [Parameter(Mandatory)]
        [string] $Operation,
        [Parameter(Mandatory)]
        [string] $Tag
    )

    $arguments = @(
        'tag', 'update',
        '--resource-id', $DocumentationSiteId,
        '--operation', $Operation,
        '--tags', $Tag,
        '--output', 'none',
        '--only-show-errors'
    )
    & az @arguments 2>$null

    if ($LASTEXITCODE -ne 0) {
        throw "az tag update が終了コード $LASTEXITCODE で失敗しました。"
    }
}
