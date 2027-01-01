<#
.SYNOPSIS
Pester tests that tie images/artifact-cache/Get-ArtifactCacheEntry.ps1 to the cache versions pinned in its Dockerfile.
.DESCRIPTION
Get-ArtifactCacheEntry.ps1 hand-parses Souin's simplefs protobuf indexes, which is only safe for the cache-handler and
simplefs versions it was validated against (windows-nano-demos issue 61). When a pin changes, these tests fail, so the
parser and its fixtures are re-checked before the bump lands. Ported from windows-nano-demos'
tests/test_artifact_cache_entry.py (PLT-0004).
.EXAMPLE
Invoke-Pester -Path ./tests/ArtifactCache.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeAll {
    $script:imageDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'images/artifact-cache'
    $script:dockerfile = Get-Content -LiteralPath (Join-Path $script:imageDir 'Dockerfile') -Raw
    $script:parser = Get-Content -LiteralPath (Join-Path $script:imageDir 'Get-ArtifactCacheEntry.ps1') -Raw

    function Get-DockerfilePin([string]$Name) {
        if ($script:dockerfile -notmatch "(?m)^\s*$Name=(\S+)") { throw "$Name is not pinned in the artifact cache's Dockerfile" }
        $Matches[1]
    }
    function Get-ValidatedVersion([string]$Name) {
        if ($script:parser -notmatch "\`$script:$Name = '([^']+)'") { throw "$Name is not recorded in Get-ArtifactCacheEntry.ps1" }
        $Matches[1]
    }
}

Describe 'Get-ArtifactCacheEntry.ps1 and the Dockerfile pins' {
    It 'was validated against the pinned cache handler' {
        Get-ValidatedVersion 'ValidatedCacheHandlerVersion' | Should -Be (Get-DockerfilePin 'CACHE_HANDLER_VERSION')
    }

    It 'was validated against the pinned simplefs storage' {
        Get-ValidatedVersion 'ValidatedSimplefsVersion' | Should -Be (Get-DockerfilePin 'SIMPLEFS_VERSION')
    }

    It 'has its Pester tests and fixtures: fresh, stale, expired and orphan payloads, with their indexes' {
        Join-Path $script:imageDir 'Get-ArtifactCacheEntry.Tests.ps1' | Should -Exist
        $cache = Join-Path $script:imageDir 'fixtures/cache'
        @(Get-ChildItem -LiteralPath $cache -File).Count | Should -BeGreaterOrEqual 4
        @(Get-ChildItem -LiteralPath (Join-Path $cache '.simplefs-index') -File -Force).Count | Should -BeGreaterOrEqual 3
    }
}

Describe 'The Caddyfile' {
    BeforeAll {
        $script:caddyfile = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../images/artifact-cache/Caddyfile') -Raw
    }

    # Image builds resolve these hosts to the cache, and curl then trusts only the cache's certificate. A host without a
    # site here fails those builds with curl (35), as PHP's did when downloads.php.net went missing.
    It 'serves <_>, which image builds resolve to the cache' -ForEach @(
        'github.com', 'codeload.github.com', 'release-assets.githubusercontent.com', 'objects.githubusercontent.com'
        'raw.githubusercontent.com', 'go.dev', 'dl.google.com', 'nodejs.org', 'static.rust-lang.org', 'windows.php.net'
        'downloads.php.net', 'getcomposer.org', 'cdn.mysql.com', 'www.farmanager.com'
    ) {
        $script:caddyfile | Should -Match "(?m)^$([regex]::Escape($_)) \{"
    }

    It 'caps the cache at 50 GB, less than the host drive has free' {
        $script:caddyfile | Should -Match '(?m)^\s*directory_size 50GB\r?$'
    }
}
