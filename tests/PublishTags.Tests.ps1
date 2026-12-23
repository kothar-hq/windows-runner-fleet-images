<#
.SYNOPSIS
Pester tests for scripts/PublishTags.psm1: the Docker Hub tags each published image gets (OP-0002).
.EXAMPLE
Invoke-Pester -Path ./tests/PublishTags.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\scripts\PublishTags.psm1') -Force
    $script:sha = '0123456789abcdef0123456789abcdef01234567'
    $script:june = [datetime]'2026-06-15T12:00:00Z'
}

Describe 'Get-PublishTag' {
    It 'names the four tags OP-0002 defines, in push order' {
        Get-PublishTag -WindowsVersion 2022 -OsBuild '20348.2100' -Revision $script:sha -Date $script:june | Should -Be @(
            '2022'
            '2022-20348.2100'
            '2022-2026-06'
            '2022-20348.2100-0123456'
        )
    }

    It 'uses the commit''s first seven digits for the immutable tag' {
        (Get-PublishTag -WindowsVersion 2025 -OsBuild '26100.1' -Revision $script:sha -Date $script:june)[-1] | Should -Be '2025-26100.1-0123456'
    }

    It 'takes the publication month in UTC, so a run just after midnight local time still gets the right month' {
        $late = [datetime]'2026-07-01T02:00:00+05:00'
        (Get-PublishTag -WindowsVersion 2019 -OsBuild '17763.1' -Revision $script:sha -Date $late)[2] | Should -Be '2019-2026-06'
    }

    It 'rejects a Windows version it doesn''t build' {
        { Get-PublishTag -WindowsVersion 2016 -OsBuild '1.1' -Revision $script:sha -Date $script:june } | Should -Throw
    }

    It 'rejects a revision that isn''t a full commit' {
        { Get-PublishTag -WindowsVersion 2022 -OsBuild '1.1' -Revision 'abc1234' -Date $script:june } | Should -Throw
    }
}

Describe 'Get-OsBuild' {
    It 'takes the last two parts of the OS version' {
        Get-OsBuild '10.0.20348.2100' | Should -Be '20348.2100'
        Get-OsBuild '10.0.26100.1' | Should -Be '26100.1'
    }

    It 'rejects a version that isn''t one' {
        { Get-OsBuild 'windows' } | Should -Throw
    }
}

Describe 'Get-ImageLabel' {
    BeforeAll {
        $script:labels = Get-ImageLabel -Repository 'zippy1981/windows-nano-gh-runner' -RepositoryUrl 'https://github.com/kothar-hq/windows-runner-fleet-images' `
            -Revision $script:sha -Created $script:june -Description 'A GitHub Actions runner' -Context 'images/gh-runner' `
            -BaseImage 'zippy1981/nanoserver-base:ltsc2022-pwshlts' -BaseDigest ('sha256:' + ('a' * 64))
    }

    It 'names the revision, the source and the documentation at that revision' {
        $script:labels['org.opencontainers.image.revision'] | Should -Be $script:sha
        $script:labels['org.opencontainers.image.source'] | Should -Be 'https://github.com/kothar-hq/windows-runner-fleet-images'
        $script:labels['org.opencontainers.image.documentation'] | Should -Be "https://github.com/kothar-hq/windows-runner-fleet-images/blob/$script:sha/images/gh-runner/README.md"
    }

    It 'records the base the image was built on, by name and digest' {
        $script:labels['org.opencontainers.image.base.name'] | Should -Be 'zippy1981/nanoserver-base:ltsc2022-pwshlts'
        $script:labels['org.opencontainers.image.base.digest'] | Should -Be ('sha256:' + ('a' * 64))
    }

    It 'writes the creation time in UTC, and the title is the repository''s name' {
        $script:labels['org.opencontainers.image.created'] | Should -Be '2026-06-15T12:00:00Z'
        $script:labels['org.opencontainers.image.title'] | Should -Be 'windows-nano-gh-runner'
    }
}
