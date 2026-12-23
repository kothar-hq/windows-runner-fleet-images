<#
.SYNOPSIS
Finds newer releases of the tools the image Dockerfiles pin, and updates the pins to them with their SHA-256s (SEC-0001).
.DESCRIPTION
Checks the runner, MinGit, the docker CLI, Go and Caddy. For each tool with a newer release than its Dockerfile pins, it
reads the new release's SHA-256 from upstream (GitHub's asset digests, go.dev's release index, or the zip itself for docker,
which publishes none) and rewrites the version and hash in the Dockerfile. Caddy has no SHA-256 pinned, so only its version
moves. -DryRun reports what would change and writes nothing.

The watch workflow (.github/workflows/watch-tool-versions.yml) runs this weekly, and opens a pull request for the changes,
which builds and scans them before anyone merges.
.PARAMETER DryRun
Report the newer releases; change nothing.
.PARAMETER RepositoryRoot
The repository to update. Defaults to the parent of this script's folder.
.EXAMPLE
./scripts/Update-ToolPin.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [switch] $DryRun,
    [string] $RepositoryRoot = (Split-Path $PSScriptRoot -Parent)
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ToolPins.psm1') -Force

function Get-GitHubLatestTag([string] $Repository) {
    (gh api "repos/$Repository/releases/latest" --jq .tag_name)
}

function Get-GitHubAssetDigest([string] $Repository, [string] $Tag, [string] $Asset) {
    $digest = gh api "repos/$Repository/releases/tags/$Tag" --jq ".assets[] | select(.name==`"$Asset`") | .digest"
    if ($digest -notmatch '^sha256:([0-9a-f]{64})$') { throw "$Asset in $Repository $Tag has no SHA-256 digest" }
    $Matches[1]
}

function Get-FileSha256([string] $Url) {
    # To a file, never into a pipe (PLT-0001)
    $dir = Join-Path ([IO.Path]::GetTempPath()) "toolpin-$([guid]::NewGuid().ToString('n'))"
    New-Item -ItemType Directory -Path $dir | Out-Null
    try {
        $file = Join-Path $dir 'download'
        Invoke-WebRequest -Uri $Url -OutFile $file -UseBasicParsing
        (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    finally { Remove-Item -LiteralPath $dir -Recurse -Force }
}

function Get-GoRelease {
    # go.dev's release index: the newest stable release and its windows-amd64 zip's SHA-256
    $releases = Invoke-RestMethod -Uri 'https://go.dev/dl/?mode=json' -UseBasicParsing
    $stable = $releases | Where-Object stable | Select-Object -First 1
    $zip = $stable.files | Where-Object { $_.os -eq 'windows' -and $_.arch -eq 'amd64' -and $_.kind -eq 'archive' } | Select-Object -First 1
    [pscustomobject]@{ Version = $stable.version -replace '^go', ''; Sha256 = $zip.sha256 }
}

$dockerfiles = @{
    Runner = Join-Path $RepositoryRoot 'images/gh-runner/Dockerfile'
    Cache  = Join-Path $RepositoryRoot 'images/artifact-cache/Dockerfile'
}
$runnerText = Get-Content -LiteralPath $dockerfiles.Runner -Raw
$cacheText = Get-Content -LiteralPath $dockerfiles.Cache -Raw
$changes = [Collections.Generic.List[string]]::new()

# The Actions runner
$runnerTag = Get-GitHubLatestTag 'actions/runner'
$runnerVersion = $runnerTag -replace '^v', ''
if ($runnerVersion -ne (Get-PinValue $runnerText 'RUNNER_VERSION')) {
    $sha = Get-GitHubAssetDigest 'actions/runner' $runnerTag "actions-runner-win-x64-$runnerVersion.zip"
    $runnerText = Convert-PinValue (Convert-PinValue $runnerText 'RUNNER_VERSION' $runnerVersion) 'RUNNER_SHA256' $sha
    $changes.Add("RUNNER_VERSION $runnerVersion")
}

# MinGit (git-for-windows, busybox flavour, as the Dockerfile fetches it)
$gitTag = Get-GitHubLatestTag 'git-for-windows/git'
$minGitVersion = Get-MinGitVersionFromTag $gitTag
if ($minGitVersion -ne (Get-PinValue $runnerText 'MINGIT_VERSION')) {
    $sha = Get-GitHubAssetDigest 'git-for-windows/git' $gitTag "MinGit-$minGitVersion-busybox-64-bit.zip"
    $runnerText = Convert-PinValue $runnerText 'MINGIT_VERSION' $minGitVersion
    $runnerText = Convert-PinValue $runnerText 'MINGIT_TAG' $gitTag
    $runnerText = Convert-PinValue $runnerText 'MINGIT_SHA256' $sha
    $changes.Add("MINGIT_VERSION $minGitVersion")
}

# The docker CLI: download.docker.com publishes no digest, so the zip's own is computed
$dockerIndex = (Invoke-WebRequest -Uri 'https://download.docker.com/win/static/stable/x86_64/' -UseBasicParsing).Content
$dockerVersion = Get-NewestDockerVersion $dockerIndex
if ($dockerVersion -ne (Get-PinValue $runnerText 'DOCKER_VERSION')) {
    $sha = Get-FileSha256 "https://download.docker.com/win/static/stable/x86_64/docker-$dockerVersion.zip"
    $runnerText = Convert-PinValue (Convert-PinValue $runnerText 'DOCKER_VERSION' $dockerVersion) 'DOCKER_SHA256' $sha
    $changes.Add("DOCKER_VERSION $dockerVersion")
}

# Go, for the artifact cache's build: go.dev publishes each zip's SHA-256
$go = Get-GoRelease
if ($go.Version -ne (Get-PinValue $cacheText 'GO_VERSION')) {
    $cacheText = Convert-PinValue (Convert-PinValue $cacheText 'GO_VERSION' $go.Version) 'GO_SHA256' $go.Sha256
    $changes.Add("GO_VERSION $($go.Version)")
}

# Caddy: its version moves; its source is built and scanned in the image, and no archive hash is pinned
$caddyTag = Get-GitHubLatestTag 'caddyserver/caddy'
if ($caddyTag -ne (Get-PinValue $cacheText 'CADDY_VERSION')) {
    $cacheText = Convert-PinValue $cacheText 'CADDY_VERSION' $caddyTag
    $changes.Add("CADDY_VERSION $caddyTag")
}

if ($changes.Count -eq 0) { 'Every pin is the newest release.' | Out-Host; return }
$changes | ForEach-Object { "newer: $_" } | Out-Host
if ($DryRun) { return }

[IO.File]::WriteAllText($dockerfiles.Runner, $runnerText, [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText($dockerfiles.Cache, $cacheText, [Text.UTF8Encoding]::new($false))
if ($env:GITHUB_OUTPUT) { "changed=$($changes -join '; ')" | Add-Content -LiteralPath $env:GITHUB_OUTPUT }
