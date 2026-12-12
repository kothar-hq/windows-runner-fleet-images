<#
.SYNOPSIS
Downloads the tools the runner image pins, checks each against its pinned SHA-256, and unpacks it for scanning.

.DESCRIPTION
Reads each tool's version and SHA-256 from the ENV block of images/gh-runner/Dockerfile, downloads the same file the
Dockerfile does, and fails if its hash differs. Used by .github/workflows/scan-binaries.yml, which scans what this
returns; it runs on Linux and Windows. Adapted from zippy1981/windows-nano-baseimages' Save-PinnedTool.ps1.

The download URLs below mirror the Dockerfile's RUN steps. If one drifts, the download or the hash check fails here
rather than scanning the wrong file.

The artifact cache's caddy.exe isn't here: it is built from source inside the image, so scan-images.yml scans it in
the published image instead.

.PARAMETER Tool
The tools to fetch: runner (the GitHub Actions runner), docker (the docker CLI zip) and mingit. Defaults to all.

.PARAMETER OutDirectory
Where to put them: one folder per tool, holding the download and what it unpacked to.

.PARAMETER Dockerfile
The Dockerfile that pins them. Defaults to images/gh-runner/Dockerfile. Tests pass their own.

.EXAMPLE
./scripts/Save-PinnedTool.ps1 -Tool runner -OutDirectory $env:RUNNER_TEMP/tools

.OUTPUTS
One object per tool: Tool, Version, Sha256, Url, Path (the unpacked folder), Dockerfile and Line (the repo-relative
Dockerfile and the line of the tool's SHA-256 pin), and Cpe (the NVD name of the tool itself, or empty).
#>
[CmdletBinding()]
[OutputType([pscustomobject])]
param(
    [ValidateSet('runner', 'docker', 'mingit')]
    [string[]] $Tool = @('runner', 'docker', 'mingit'),

    [Parameter(Mandatory)]
    [string] $OutDirectory,

    [string] $Dockerfile = (Join-Path (Split-Path $PSScriptRoot -Parent) 'images/gh-runner/Dockerfile')
)

$ErrorActionPreference = 'Stop'

# Version and SHA-256 variables, and how the Dockerfile builds each URL from them
$catalog = [ordered]@{
    runner = @{ Version = 'RUNNER_VERSION'; Sha256 = 'RUNNER_SHA256'; Url = { param($v) "https://github.com/actions/runner/releases/download/v$($v.RUNNER_VERSION)/actions-runner-win-x64-$($v.RUNNER_VERSION).zip" }; Cpe = { '' } }
    docker = @{ Version = 'DOCKER_VERSION'; Sha256 = 'DOCKER_SHA256'; Url = { param($v) "https://download.docker.com/win/static/stable/x86_64/docker-$($v.DOCKER_VERSION).zip" }; Cpe = { '' } }
    mingit = @{ Version = 'MINGIT_VERSION'; Sha256 = 'MINGIT_SHA256'; Url = { param($v) "https://github.com/git-for-windows/git/releases/download/$($v.MINGIT_TAG)/MinGit-$($v.MINGIT_VERSION)-busybox-64-bit.zip" }; Cpe = { param($v) "cpe:2.3:a:git-scm:git:$(($v.MINGIT_VERSION -split '\.')[0..2] -join '.'):*:*:*:*:*:*:*" } }
}

# NAME=value pairs from the Dockerfile's ENV lines, with the line each is on
$lines = @(Get-Content -LiteralPath $Dockerfile)
$values = @{}
$lineOf = @{}
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*(?:ENV\s+)?([A-Z][A-Z0-9_]*)=("?)([^"\s\\]+)\2\s*\\?\s*$') {
        $values[$Matches[1]] = $Matches[3]
        $lineOf[$Matches[1]] = $i + 1
    }
}
$root = Split-Path $PSScriptRoot -Parent
$dockerfileName = ([IO.Path]::GetRelativePath($root, (Resolve-Path -LiteralPath $Dockerfile))) -replace '\\', '/'

foreach ($name in $Tool) {
    $entry = $catalog[$name]
    foreach ($var in $entry.Version, $entry.Sha256) {
        if (-not $values.ContainsKey($var)) { throw "$var isn't pinned in $dockerfileName" }
    }
    $sha256 = $values[$entry.Sha256].ToLowerInvariant()
    if ($sha256 -notmatch '^[0-9a-f]{64}$') { throw "$($entry.Sha256) in $dockerfileName isn't a SHA-256: $sha256" }
    $url = & $entry.Url $values

    $dir = Join-Path $OutDirectory $name
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    New-Item -ItemType Directory -Path $dir | Out-Null
    $zip = Join-Path $dir ([IO.Path]::GetFileName(([uri]$url).AbsolutePath))
    Write-Verbose "Downloading $url"
    # To a file, never into a pipe (PLT-0001)
    # curl.exe on Windows, where the name curl alone can mean an alias; curl elsewhere
    $curl = $IsWindows ? 'curl.exe' : 'curl'
    & $curl -fsSL --retry 3 -o $zip $url
    if ($LASTEXITCODE) { throw "downloading $url failed: curl exit code $LASTEXITCODE" }
    $actual = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $sha256) {
        Remove-Item -LiteralPath $zip -Force
        throw "$name $($values[$entry.Version]): $url has SHA-256 $actual, but $dockerfileName pins $sha256"
    }
    $unpacked = Join-Path $dir 'files'
    Expand-Archive -LiteralPath $zip -DestinationPath $unpacked
    [pscustomobject]@{
        Tool       = $name
        Version    = $values[$entry.Version]
        Sha256     = $sha256
        Url        = $url
        Path       = $unpacked
        Dockerfile = $dockerfileName
        Line       = $lineOf[$entry.Sha256]
        Cpe        = & $entry.Cpe $values
    }
}
