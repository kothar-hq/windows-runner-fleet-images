<#
.SYNOPSIS
Writes the Windows versions an image's workflow builds this run, as a JSON list, for the workflow's matrix (OP-0003).
.DESCRIPTION
Reads the base tags from the image's Dockerfile, reads each base's current digest and the base digest its published
image records (the org.opencontainers.image.base.digest label), and decides with scripts/RebuildPlan.psm1. Writes
versions=<json> to $GITHUB_OUTPUT when it runs in Actions, and prints the decision either way. Needs docker buildx,
which the ubuntu runner has, and reads the registry anonymously.
.PARAMETER Reason
all (a push, a pull request or a manual run), dispatch (a base was published) or schedule (a daily check).
.PARAMETER Repository
The published repository, for example zippy1981/windows-nano-gh-runner.
.PARAMETER Context
The image folder, whose Dockerfile the base tags come from.
.PARAMETER WindowsVersion
The versions the image builds, as a JSON list, for example ["2019","2022","2025"].
.PARAMETER DispatchedTag
The base tags a dispatch named, comma-separated, for example ltsc2022-pwshlts. Empty for any other reason.
.EXAMPLE
./scripts/Get-RebuildPlan.ps1 -Reason dispatch -Repository zippy1981/windows-nano-gh-runner -Context images/gh-runner -WindowsVersion '["2019","2022","2025"]' -DispatchedTag 'ltsc2022-pwshlts'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidateSet('all', 'dispatch', 'schedule')] [string] $Reason,
    [Parameter(Mandatory)] [string] $Repository,
    [Parameter(Mandatory)] [string] $Context,
    [Parameter(Mandatory)] [string] $WindowsVersion,
    [string] $DispatchedTag = ''
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'RebuildPlan.psm1') -Force

function Get-Digest([string] $Reference) {
    $json = docker buildx imagetools inspect $Reference --format '{{json .Manifest}}'
    if ($LASTEXITCODE) { throw "reading $Reference failed: $LASTEXITCODE" }
    ($json | ConvertFrom-Json).digest
}

function Get-PublishedBaseDigest([string] $Reference) {
    # The label on the published image records the base it was built on. A tag that isn't published yet has none, so
    # it rebuilds.
    try { $digest = Get-Digest $Reference } catch { return '' }
    $config = docker buildx imagetools inspect "$($Repository)@$digest" --format '{{json .Image}}' | ConvertFrom-Json
    if (-not $config.config.Labels) { return '' }
    [string]$config.config.Labels.'org.opencontainers.image.base.digest'
}

$dockerfile = Get-Content -LiteralPath (Join-Path $Context 'Dockerfile')
$dispatched = @($DispatchedTag -split ',' | Where-Object { $_ })
$selected = foreach ($version in ($WindowsVersion | ConvertFrom-Json)) {
    $baseTag = @(Get-BaseTag -DockerfileLine $dockerfile -WindowsVersion $version)
    $primary = $baseTag[0]
    if ($Reason -eq 'all') {
        $rebuild = $true
    }
    else {
        $current = Get-Digest $primary
        $published = Get-PublishedBaseDigest "$($Repository):$version"
        $rebuild = Test-Rebuild -Reason $Reason -BaseTag $baseTag -DispatchedTag $dispatched `
            -PublishedBaseDigest $published -CurrentBaseDigest $current
    }
    "Windows $version ($primary): $(if ($rebuild) { 'rebuild' } else { 'unchanged' })" | Out-Host
    if ($rebuild) { $version }
}
$json = ConvertTo-Json -InputObject @($selected) -Compress
"versions=$json" | Add-Content -LiteralPath $env:GITHUB_OUTPUT -ErrorAction SilentlyContinue
$json
