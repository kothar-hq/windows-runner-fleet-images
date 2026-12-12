<#
.SYNOPSIS
Pester tests for scripts/Save-PinnedTool.ps1.
.DESCRIPTION
Mocks curl, so nothing is downloaded: a small zip stands in for each release, and a test Dockerfile pins its hash.
Also checks that the real runner Dockerfile pins every tool the scan knows.
.EXAMPLE
Invoke-Pester -Path ./tests/Save-PinnedTool.Tests.ps1
#>
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'The curl mock records its calls where the script can see them')]
[CmdletBinding()]
param()

BeforeAll {
    $script:saver = Join-Path $PSScriptRoot '..\scripts\Save-PinnedTool.ps1'
    $staging = Join-Path $TestDrive 'release'
    New-Item -ItemType Directory -Path $staging | Out-Null
    Set-Content -LiteralPath (Join-Path $staging 'tool.exe') -Value 'stand-in'
    $script:zip = Join-Path $TestDrive 'release.zip'
    Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $script:zip
    $script:hash = (Get-FileHash -LiteralPath $script:zip -Algorithm SHA256).Hash.ToLowerInvariant()

    function Get-TestDockerfile([string]$Sha256) {
        $path = Join-Path $TestDrive "Dockerfile-$([guid]::NewGuid().ToString('n'))"
        @(
            'ENV \'
            '    RUNNER_VERSION=2.0.0 \'
            "    RUNNER_SHA256=$Sha256 \"
            '    DOCKER_VERSION=29.0.0 \'
            "    DOCKER_SHA256=$Sha256 \"
            '    MINGIT_VERSION=2.56.0.4 \'
            '    MINGIT_TAG=v2.56.0.windows.4 \'
            "    MINGIT_SHA256=$Sha256 \"
            '    RUNNER_DIR="C:\\actions-runner"'
        ) | Set-Content -LiteralPath $path
        $path
    }
}

Describe 'Save-PinnedTool.ps1' {
    BeforeEach {
        $global:SaveToolUrls = [Collections.Generic.List[string]]::new()
        $global:SaveToolZip = $script:zip
        Mock curl.exe {
            $global:SaveToolUrls.Add($args[-1])
            Copy-Item -LiteralPath $global:SaveToolZip -Destination $args[[array]::IndexOf($args, '-o') + 1]
            $global:LASTEXITCODE = 0
        }
        $script:out = Join-Path $TestDrive "out-$([guid]::NewGuid().ToString('n'))"
    }
    AfterAll { Remove-Variable SaveToolUrls, SaveToolZip -Scope Global -ErrorAction SilentlyContinue }

    It 'downloads each tool from the URL the Dockerfile uses, checks it and unpacks it' {
        $tools = & $script:saver -OutDirectory $script:out -Dockerfile (Get-TestDockerfile $script:hash)
        $tools.Tool | Should -Be @('runner', 'docker', 'mingit')
        $global:SaveToolUrls | Should -Be @(
            'https://github.com/actions/runner/releases/download/v2.0.0/actions-runner-win-x64-2.0.0.zip'
            'https://download.docker.com/win/static/stable/x86_64/docker-29.0.0.zip'
            'https://github.com/git-for-windows/git/releases/download/v2.56.0.windows.4/MinGit-2.56.0.4-busybox-64-bit.zip'
        )
        foreach ($t in $tools) { Join-Path $t.Path 'tool.exe' | Should -Exist }
        ($tools | Where-Object Tool -EQ 'mingit').Cpe | Should -Be 'cpe:2.3:a:git-scm:git:2.56.0:*:*:*:*:*:*:*'
        ($tools | Where-Object Tool -EQ 'runner').Line | Should -Be 3
    }

    It 'fails, and deletes the download, when the hash differs from the pin' {
        { & $script:saver -Tool docker -OutDirectory $script:out -Dockerfile (Get-TestDockerfile ('0' * 64)) } |
            Should -Throw '*pins 0000*'
        Get-ChildItem -LiteralPath (Join-Path $script:out 'docker') -Filter *.zip | Should -BeNullOrEmpty
    }

    It 'fails when a tool has no SHA-256 pin' {
        $path = Join-Path $TestDrive 'Dockerfile-nopin'
        'ENV RUNNER_VERSION=2.0.0' | Set-Content -LiteralPath $path
        { & $script:saver -Tool runner -OutDirectory $script:out -Dockerfile $path } | Should -Throw "*RUNNER_SHA256 isn't pinned*"
    }
}

Describe 'the runner image''s Dockerfile' {
    It 'pins a version and a SHA-256 for <_>' -ForEach @('RUNNER', 'DOCKER', 'MINGIT') {
        $text = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\images\gh-runner\Dockerfile') -Raw
        $text | Should -Match "(?m)^\s*${_}_VERSION=\S+"
        $text | Should -Match "(?m)^\s*${_}_SHA256=[0-9a-f]{64}\b"
        $text | Should -Match "Get-FileHash \S+ -Algorithm SHA256\)\.Hash -ne \`$env:${_}_SHA256"
    }
}
