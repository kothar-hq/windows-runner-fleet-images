<#
.SYNOPSIS
Pester tests for scripts/Publish-DockerHubDocs.ps1: the Docker Hub text checks, run without credentials (-WhatIf).
.EXAMPLE
Invoke-Pester -Path ./tests/DockerHubDocs.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeAll {
    $script:docs = Join-Path $PSScriptRoot '..\scripts\Publish-DockerHubDocs.ps1'
    $script:root = Join-Path $PSScriptRoot '..'
    function Get-DocsOutput([string] $Context, [string] $Repository) {
        & $script:docs -Context $Context -Repository $Repository -Revision 'main' -WhatIf 6>&1 | Out-String
    }
}

Describe 'Publish-DockerHubDocs.ps1 on this repository''s images' {
    It 'checks the <Repository> text and names what it would publish' -ForEach @(
        @{ Context = 'images/gh-runner'; Repository = 'zippy1981/windows-nano-gh-runner' }
        @{ Context = 'images/artifact-cache'; Repository = 'zippy1981/windows-nano-artifact-cache' }
    ) {
        $out = Get-DocsOutput $Context $Repository
        $out | Should -Match "$([regex]::Escape($Repository)): short description \(\d+/100\)"
        $out | Should -Match "$([regex]::Escape($Repository)): categories \(\d/3\)"
        $out | Should -Match "$([regex]::Escape($Repository)): overview \d+/25000 characters"
    }

    It 'links the overview to this repository, not windows-nano-demos' {
        $out = Get-DocsOutput 'images/gh-runner' 'zippy1981/windows-nano-gh-runner'
        $out | Should -Not -Match 'windows-nano-demos'
    }
}

Describe 'Publish-DockerHubDocs.ps1 refuses documentation Docker Hub can''t show' {
    BeforeAll {
        # Folders under the repository, so the script's -Context is relative to its root on any drive
        $script:fixtureRoot = Join-Path 'tests' ".docs-fixtures-$([guid]::NewGuid().ToString('n'))"
        function Get-ImageFolder([string] $Header, [string] $Readme = '# Readme') {
            $dir = Join-Path $script:root $script:fixtureRoot ([guid]::NewGuid().ToString('n'))
            New-Item -ItemType Directory -Path $dir | Out-Null
            Set-Content -LiteralPath (Join-Path $dir 'Dockerfile') -Value $Header
            Set-Content -LiteralPath (Join-Path $dir 'README.md') -Value $Readme
            (Join-Path $script:fixtureRoot (Split-Path $dir -Leaf)) -replace '\\', '/'
        }
    }

    AfterAll {
        Remove-Item -LiteralPath (Join-Path $script:root $script:fixtureRoot) -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'needs a header that starts with the image''s description' {
        $ctx = Get-ImageFolder "FROM scratch`n# Docker Hub categories: developer-tools"
        { & $script:docs -Context $ctx -Repository 'zippy1981/x' -WhatIf } | Should -Throw "*must start with*"
    }

    It 'needs a categories line' {
        $ctx = Get-ImageFolder "# x: A short description"
        { & $script:docs -Context $ctx -Repository 'zippy1981/x' -WhatIf } | Should -Throw "*needs '# Docker Hub categories*"
    }

    It 'needs a README, which becomes the overview' {
        $dir = Join-Path $script:root $script:fixtureRoot ([guid]::NewGuid().ToString('n'))
        New-Item -ItemType Directory -Path $dir | Out-Null
        Set-Content -LiteralPath (Join-Path $dir 'Dockerfile') -Value "# x: A short description`n# Docker Hub categories: developer-tools"
        $ctx = (Join-Path $script:fixtureRoot (Split-Path $dir -Leaf)) -replace '\\', '/'
        { & $script:docs -Context $ctx -Repository 'zippy1981/x' -WhatIf } | Should -Throw "*README.md is missing*"
    }

    It 'rejects a category that isn''t a slug' {
        $ctx = Get-ImageFolder "# x: A short description`n# Docker Hub categories: Not A Slug"
        { & $script:docs -Context $ctx -Repository 'zippy1981/x' -WhatIf } | Should -Throw "*must be 1 to 3 slugs*"
    }
}
