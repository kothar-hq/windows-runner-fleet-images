<#
.SYNOPSIS
Labels a tested image and pushes it to Docker Hub under the tags OP-0002 defines.
.DESCRIPTION
Runs only from main, after the image passed its smoke test. It adds the OCI labels in a one-line build on top of the
tested image, so the pushed layers are exactly the tested ones, then pushes each tag:

  <ver>                 moving: the newest build of this Windows version
  <ver>-<os-build>      moving per OS build
  <ver>-YYYY-MM         the month it was published
  <ver>-<os-build>-<sha7>  immutable: one commit

Get-PublishTag computes those names. A push that fails partway still reports the tags that did go out, and the
script fails. The Docker Hub credentials come from DOCKERHUB_USERNAME and DOCKERHUB_TOKEN, and are kept in a throwaway
config folder that is removed afterwards (docker-hub skill).
.PARAMETER Image
The tested local image, for example wrfi-ci-gh-runner:2022-<sha>.
.PARAMETER Repository
The Docker Hub repository, for example zippy1981/windows-nano-gh-runner.
.PARAMETER Context
The image folder: its Dockerfile's first line is the image description, and its README.md is the documentation.
.PARAMETER WindowsVersion
2019, 2022 or 2025.
.PARAMETER Revision
The commit the image was built from (40 hex digits).
.PARAMETER RepositoryUrl
The GitHub repository URL, for the source and documentation labels.
.PARAMETER BaseImage
The base image the Dockerfile was built on, for example zippy1981/nanoserver-base:ltsc2022-pwshlts.
.PARAMETER BaseDigest
The base image's digest (sha256:...), read from the pulled base by the workflow.
.PARAMETER PushedTagsPath
Optional file to write the tags pushed, one per line, for later steps.
.EXAMPLE
./scripts/Publish-Image.ps1 -Image wrfi-ci-gh-runner:2022-abc -Repository zippy1981/windows-nano-gh-runner -Context images/gh-runner -WindowsVersion 2022 -Revision <sha> -RepositoryUrl https://github.com/kothar-hq/windows-runner-fleet-images -BaseImage zippy1981/nanoserver-base:ltsc2022-pwshlts -BaseDigest sha256:...
#>
[CmdletBinding(SupportsShouldProcess)]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'CI log output and workflow commands go to the host on purpose')]
param(
    [Parameter(Mandatory)] [string] $Image,
    [Parameter(Mandatory)] [string] $Repository,
    [Parameter(Mandatory)] [string] $Context,
    [Parameter(Mandatory)] [ValidateSet('2019', '2022', '2025')] [string] $WindowsVersion,
    [Parameter(Mandatory)] [ValidatePattern('^[0-9a-f]{40}$')] [string] $Revision,
    [Parameter(Mandatory)] [string] $RepositoryUrl,
    [Parameter(Mandatory)] [string] $BaseImage,
    [Parameter(Mandatory)] [ValidatePattern('^sha256:[0-9a-f]{64}$')] [string] $BaseDigest,
    [string] $PushedTagsPath
)
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'PublishTags.psm1') -Force

$created = (Get-Date).ToUniversalTime()
$osVersion = docker image inspect $Image --format '{{.OsVersion}}'
if ($LASTEXITCODE -or -not $osVersion) { throw "$Image has no OS version: docker image inspect failed" }
$tags = Get-PublishTag -WindowsVersion $WindowsVersion -OsBuild (Get-OsBuild $osVersion) -Revision $Revision -Date $created
$labels = Get-ImageLabel -Repository $Repository -RepositoryUrl $RepositoryUrl -Revision $Revision -Created $created `
    -Description ((Get-Content -LiteralPath (Join-Path $Context 'Dockerfile') -TotalCount 1) -replace '^# [\w.-]+: ', '') `
    -Context $Context -BaseImage $BaseImage -BaseDigest $BaseDigest
$labelArgs = foreach ($label in $labels.GetEnumerator()) { '--label'; "$($label.Key)=$($label.Value)" }
$labelled = "$Image-labelled"
"FROM $Image" | docker build --memory 4g @labelArgs -t $labelled -
if ($LASTEXITCODE) { throw "labelling $Image failed: $LASTEXITCODE" }

if (-not $env:DOCKERHUB_USERNAME -or -not $env:DOCKERHUB_TOKEN) {
    throw 'DOCKERHUB_USERNAME and DOCKERHUB_TOKEN must be set in the "Docker Hub zippy1981" environment'
}
$env:DOCKER_CONFIG = Join-Path ([IO.Path]::GetTempPath()) "docker-config-$([guid]::NewGuid().ToString('n'))"
New-Item -ItemType Directory -Path $env:DOCKER_CONFIG | Out-Null
$pushed = [Collections.Generic.List[string]]::new()
$failed = [Collections.Generic.List[string]]::new()
try {
    $env:DOCKERHUB_TOKEN | docker login --username $env:DOCKERHUB_USERNAME --password-stdin | Out-Null
    if ($LASTEXITCODE) { throw 'docker login failed' }
    foreach ($tag in $tags) {
        $ref = "${Repository}:$tag"
        docker tag $labelled $ref
        if (-not $PSCmdlet.ShouldProcess($ref, 'docker push')) { continue }
        # Three attempts: Docker Hub drops a connection now and then
        $ok = $false
        for ($attempt = 1; $attempt -le 3 -and -not $ok; $attempt++) {
            docker push $ref | Out-Host
            $ok = $LASTEXITCODE -eq 0
        }
        if ($ok) { $pushed.Add($ref) } else { $failed.Add($ref) }
    }
}
finally {
    docker logout | Out-Null
    Remove-Item -LiteralPath $env:DOCKER_CONFIG -Recurse -Force
    $env:DOCKER_CONFIG = $null
    docker rmi --no-prune $labelled 2>$null | Out-Null
}

if ($PushedTagsPath) { @($pushed | ForEach-Object { ($_ -split ':', 2)[1] }) | Set-Content -LiteralPath $PushedTagsPath }
$pushed | ForEach-Object { "Pushed $_" } | Out-Host
if ($env:GITHUB_STEP_SUMMARY) { $pushed | ForEach-Object { "Pushed ``$_``" } | Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY }
if ($failed.Count) { throw "push failed for $($failed.Count) tags: $($failed -join ', ')" }
