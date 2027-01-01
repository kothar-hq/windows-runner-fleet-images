<#
.SYNOPSIS
Pester tests for this repository's conventions: Dockerfiles (PLT-0001), downloads, and workflows (SEC-0001).
.DESCRIPTION
Ported from windows-nano-demos' pytest convention tests, where the images came from, and kept to the rules that apply
here. Each rule is tested over every file it covers, and each detector is tested against examples it must catch and
allow. Reads workflows with the powershell-yaml module (pinned in ci.yml).
.EXAMPLE
Invoke-Pester -Path ./tests/Conventions.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeDiscovery {
    $root = Split-Path $PSScriptRoot -Parent
    $script:dockerfiles = @(Get-ChildItem -Path (Join-Path $root 'images') -Filter Dockerfile -Recurse -File |
            ForEach-Object { @{ Path = $_.FullName; Name = [IO.Path]::GetRelativePath($root, $_.FullName) -replace '\\', '/' } })
    $script:workflows = @(Get-ChildItem -Path (Join-Path $root '.github/workflows') -Include '*.yml', '*.yaml' -Recurse -File |
            ForEach-Object { @{ Path = $_.FullName; Name = $_.Name } })
    $script:scripts = @(git -C $root ls-files -- '*Dockerfile' '*.cmd' '*.bat' '*.ps1' '*.psm1' '*.sh' '*.yml' '*.yaml' |
            Where-Object { $_ -notlike 'tests/*' } |
            ForEach-Object { @{ Path = Join-Path $root $_; Name = $_ } })
}

BeforeAll {
    if (-not (Get-Module -ListAvailable powershell-yaml)) {
        throw 'The workflow tests read YAML with the powershell-yaml module: Install-PSResource powershell-yaml -Version 0.4.12 -TrustRepository'
    }
    Import-Module powershell-yaml

    # A download piped into tar: libarchive on Windows silently drops the start of a zip read from a pipe
    # (zippy1981/windows-nano-baseimages#8). Matches a pipe into tar, bsdtar or tar.exe, with or without a path or quotes.
    $script:tarFromPipe = '(?i)\|\s*&?\s*["'']?(?:[^\s|"'']*[\\/])?(?:bsd)?tar(?:\.exe)?["'']?(?=\s|$)'
    $script:commentLine = '(?i)^\s*(?:#|rem(?:\s|$)|::)'
    function Get-TarFromPipeLine([string]$Text) {
        $n = 0
        foreach ($line in $Text -split "`r?`n") {
            $n++
            if ($line -notmatch $script:commentLine -and $line -match $script:tarFromPipe) { "${n}: $line" }
        }
    }

    # The comment block directly above line $Index: the run of '#' lines that ends on the line before it
    function Get-CommentAbove([string[]]$Lines, [int]$Index) {
        $block = @()
        for ($i = $Index - 1; $i -ge 0 -and $Lines[$i] -match '^\s*#'; $i--) { $block = , $Lines[$i] + $block }
        $block
    }

    # Line numbers (1-based) of Server Core FROM lines without a 'Server Core needed:' comment directly above
    function Get-UnjustifiedServerCoreStage([string]$Text) {
        $lines = $Text -split "`r?`n"
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '(?i)^FROM\s+(?:--\S+\s+)*mcr\.microsoft\.com/windows/servercore\b' -and
                -not ((Get-CommentAbove $lines $i) -match 'Server Core needed:')) { $i + 1 }
        }
    }

    # The jobs of a workflow, as (name, job) pairs
    function Get-WorkflowJob([string]$Path) {
        $workflow = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Yaml
        foreach ($job in $workflow['jobs'].GetEnumerator()) { [pscustomobject]@{ Name = $job.Key; Job = $job.Value } }
    }

    function Test-SelfHosted($Job) { @($Job['runs-on']) -contains 'self-hosted' }
}

Describe 'Dockerfile <Name>' -ForEach $script:dockerfiles {
    BeforeAll {
        $script:text = Get-Content -LiteralPath $Path -Raw
        $script:lines = $script:text -split "`r?`n"
    }

    It 'starts with a one-line description of the image' {
        $script:lines[0] | Should -Match '^# [\w.-]+: \S.{20,}'
    }

    It 'shows how to build it in its header' {
        $header = ($script:lines | Select-Object -First 30 | Where-Object { $_ -match '^#' }) -join "`n"
        $header | Should -Match 'docker build'
        $header | Should -Match '--build-arg'
    }

    It 'documents each build argument where it is first declared, with how to set it' {
        $seen = @{}
        for ($i = 0; $i -lt $script:lines.Count; $i++) {
            if ($script:lines[$i] -match '^ARG\s+([A-Za-z_][A-Za-z0-9_]*)' -and -not $seen.ContainsKey($Matches[1])) {
                $name = $Matches[1]; $seen[$name] = $true
                $comments = Get-CommentAbove $script:lines $i
                $comments | Should -Not -BeNullOrEmpty -Because "ARG $name needs a comment saying what it does"
                ($comments -join "`n") | Should -Match "--build-arg $name=" -Because "ARG $name's comment says how to set it"
            }
        }
    }

    It 'takes WINDOWS_VERSION, defaulting to 2025' {
        $script:text | Should -Match '(?m)^ARG WINDOWS_VERSION=2025\s*$'
    }

    It 'takes BASE_IMAGE, defaulting to zippy1981/nanoserver-base for that version' {
        $script:text | Should -Match '(?m)^ARG BASE_IMAGE=zippy1981/nanoserver-base:ltsc\$\{WINDOWS_VERSION\}(-pwshlts)?\s*$'
    }

    It 'ends with FROM ${BASE_IMAGE}' {
        @($script:lines | Where-Object { $_ -match '^FROM\s' })[-1] | Should -Match '^FROM \$\{BASE_IMAGE\}\s*$'
    }

    It 'says why any Server Core stage is needed' {
        Get-UnjustifiedServerCoreStage $script:text | Should -BeNullOrEmpty
    }
}

Describe 'Downloads' {
    It '<Name> never pipes a download into tar' -ForEach $script:scripts {
        Get-TarFromPipeLine (Get-Content -LiteralPath $Path -Raw) | Should -BeNullOrEmpty
    }

    It 'the rule catches <Line>' -ForEach @(
        @{ Line = 'curl -fsSL https://example.com/a.zip | tar -xf - -C C:\' }
        @{ Line = 'curl.exe -L $url | & "C:\Windows\System32\tar.exe" -xf -' }
        @{ Line = 'Invoke-WebRequest $u | bsdtar -xf -' }
    ) {
        Get-TarFromPipeLine $Line | Should -Not -BeNullOrEmpty
    }

    It 'the rule allows <Line>' -ForEach @(
        @{ Line = 'curl -fsSLo C:\dl\a.zip https://example.com/a.zip && tar -xf C:\dl\a.zip -C C:\' }
        @{ Line = 'tar -xf a.tar.gz' }
        @{ Line = '# curl | tar -xf - drops files, so download first' }
        @{ Line = 'rem curl | tar -xf - is unsafe' }
    ) {
        Get-TarFromPipeLine $Line | Should -BeNullOrEmpty
    }

    It 'the Server Core rule finds an unexplained stage and accepts an explained one' {
        Get-UnjustifiedServerCoreStage "FROM mcr.microsoft.com/windows/servercore:ltsc2025 AS dlls" | Should -Be 1
        Get-UnjustifiedServerCoreStage "# Server Core needed: msiexec`nFROM mcr.microsoft.com/windows/servercore:ltsc2025 AS msi" | Should -BeNullOrEmpty
    }
}

Describe 'Workflow <Name>' -ForEach $script:workflows {
    # Docker's ancestor filter also matches containers of images built on top of the named one. The published runner image
    # is built on the CI image, so a cleanup that trusts the filter alone removes the live runners.
    It 'checks a container''s own image before removing what the ancestor filter found' {
        $text = Get-Content -LiteralPath $Path -Raw
        $filters = [regex]::Matches($text, '--filter\s+"?ancestor=').Count
        $checked = [regex]::Matches($text, '--filter\s+"?ancestor=[^\r\n]*\|\s*Where-Object \{ \(docker inspect \$_ --format ''\{\{\.Config\.Image\}\}''\) -eq').Count
        $checked | Should -Be $filters
    }

    BeforeAll {
        $script:jobs = @(Get-WorkflowJob $Path)
        $script:uses = @(Select-String -LiteralPath $Path -Pattern '^\s*(?:-\s*)?uses:\s*(\S+)' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    }

    It 'pins every action to a commit' {
        foreach ($ref in $script:uses | Where-Object { $_ -notlike './*' -and $_ -notlike 'docker://*' }) {
            $ref | Should -Match '@[0-9a-f]{40}$' -Because "$ref must be pinned to a full commit SHA (SEC-0001)"
        }
    }

    It 'gives every job a timeout' {
        foreach ($job in $script:jobs | Where-Object { -not $_.Job['uses'] }) {
            $job.Job['timeout-minutes'] | Should -Not -BeNullOrEmpty -Because "job $($job.Name) needs timeout-minutes"
        }
    }

    It 'runs self-hosted jobs only on the kothar-windows runners, behind the fork guard' {
        foreach ($job in $script:jobs | Where-Object { Test-SelfHosted $_.Job }) {
            @($job.Job['runs-on']) | Should -Contain 'kothar-windows' -Because "job $($job.Name) runs on the organization's runners (SEC-0001)"
            "$($job.Job['if'])" | Should -Match ([regex]::Escape('github.event.pull_request.head.repo.full_name == github.repository')) -Because "job $($job.Name) needs the fork guard"
        }
    }

    It 'never uses pull_request_target' {
        Get-Content -LiteralPath $Path -Raw | Should -Not -Match '(?m)^\s*pull_request_target\s*:'
    }
}
