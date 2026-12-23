<#
.SYNOPSIS
Pester tests for scripts/ToolPins.psm1, which Update-ToolPin.ps1 uses to read and rewrite the Dockerfile pins.
.EXAMPLE
Invoke-Pester -Path ./tests/ToolPins.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\scripts\ToolPins.psm1') -Force
    $script:dockerfile = @'
ENV \
    RUNNER_VERSION=2.339.0 \
    RUNNER_SHA256=49e22434985b55afba13e17301bdb2a67eee043f5528f65f261a6e7dda2bfded \
    DOCKER_VERSION=29.9.3 \
    MINGIT_VERSION=2.56.1.2 \
    MINGIT_TAG=v2.56.1.windows.2
RUN echo RUNNER_VERSION=not-a-pin
'@
    # Windows checkouts of this file have CRLF line ends; the Dockerfile's are LF
    $script:dockerfile = $script:dockerfile -replace "`r", ''
}

Describe 'Get-PinValue' {
    It 'reads the value of a pin, ignoring a line continuation' {
        Get-PinValue $script:dockerfile 'RUNNER_VERSION' | Should -Be '2.339.0'
        Get-PinValue $script:dockerfile 'DOCKER_VERSION' | Should -Be '29.9.3'
    }

    It 'doesn''t mistake a name that starts with the same words' {
        Get-PinValue $script:dockerfile 'RUNNER_SHA256' | Should -Be '49e22434985b55afba13e17301bdb2a67eee043f5528f65f261a6e7dda2bfded'
    }

    It 'fails for a pin the Dockerfile doesn''t have' {
        { Get-PinValue $script:dockerfile 'GO_VERSION' } | Should -Throw "*GO_VERSION isn't pinned*"
    }
}

Describe 'Convert-PinValue' {
    It 'rewrites the value and keeps the line continuation' {
        $new = Convert-PinValue $script:dockerfile 'RUNNER_VERSION' '2.340.0'
        $new | Should -Match '(?m)^    RUNNER_VERSION=2\.340\.0 \\$'
        Get-PinValue $new 'RUNNER_VERSION' | Should -Be '2.340.0'
    }

    It 'leaves the other lines, and a RUN line that mentions the pin, alone' {
        $new = Convert-PinValue $script:dockerfile 'RUNNER_VERSION' '2.340.0'
        $new | Should -Match '(?m)^RUN echo RUNNER_VERSION=not-a-pin$'
        $new | Should -Match '(?m)^    DOCKER_VERSION=29\.9\.3 \\$'
    }

    It 'fails for a pin the Dockerfile doesn''t have' {
        { Convert-PinValue $script:dockerfile 'GO_VERSION' '1.27.5' } | Should -Throw "*GO_VERSION isn't pinned*"
    }
}

Describe 'Get-MinGitVersionFromTag' {
    It 'turns git-for-windows'' tag into MinGit''s version' {
        Get-MinGitVersionFromTag 'v2.56.1.windows.2' | Should -Be '2.56.1.2'
    }

    It 'rejects a tag that isn''t a Windows release' {
        { Get-MinGitVersionFromTag 'v2.98.0-rc1.windows.1' } | Should -Throw
        { Get-MinGitVersionFromTag 'v2.56.1' } | Should -Throw
    }
}

Describe 'Get-NewestDockerVersion' {
    It 'takes the highest stable CLI zip in the download index' {
        $index = '<a href="docker-29.9.3.zip">a</a> <a href="docker-29.10.0.zip">b</a> <a href="docker-28.5.2.zip">c</a>'
        Get-NewestDockerVersion $index | Should -Be '29.10.0'
    }

    It 'fails when the index lists no CLI zips' {
        { Get-NewestDockerVersion '<html></html>' } | Should -Throw '*no docker CLI zips*'
    }
}
