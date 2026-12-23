<#
.SYNOPSIS
Pester tests for scripts/RebuildPlan.psm1: which legs rebuild when a nanoserver-base is published (OP-0003).
.EXAMPLE
Invoke-Pester -Path ./tests/RebuildPlan.Tests.ps1
#>
[CmdletBinding()]
param()

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\scripts\RebuildPlan.psm1') -Force
    $script:gh = 'ARG WINDOWS_VERSION=2025', 'ARG BASE_IMAGE=zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}-pwshlts', 'FROM ${BASE_IMAGE}'
    $script:cache = 'ARG WINDOWS_VERSION=2025', 'ARG BASE_IMAGE=zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}', 'FROM zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}-pwshlts AS build', 'FROM ${BASE_IMAGE}'
    $script:digestA = 'sha256:' + ('a' * 64)
    $script:digestB = 'sha256:' + ('b' * 64)
}

Describe 'Get-BaseTag' {
    It 'takes the base the Dockerfile declares, for the version' {
        Get-BaseTag -DockerfileLine $script:gh -WindowsVersion 2022 | Should -Be @('zippy1981/nanoserver-base:ltsc2022-pwshlts')
    }

    It 'lists every base a build stage uses, the declared one first' {
        Get-BaseTag -DockerfileLine $script:cache -WindowsVersion 2025 | Should -Be @(
            'zippy1981/nanoserver-base:ltsc2025'
            'zippy1981/nanoserver-base:ltsc2025-pwshlts'
        )
    }

    It 'takes a Dockerfile''s lines as they are, blank ones included' {
        Get-BaseTag -DockerfileLine @('', 'ARG WINDOWS_VERSION=2025', '', 'ARG BASE_IMAGE=zippy1981/nanoserver-base:ltsc${WINDOWS_VERSION}-pwshlts', '') -WindowsVersion 2025 |
            Should -Be @('zippy1981/nanoserver-base:ltsc2025-pwshlts')
    }

    It 'finds no base in a Dockerfile that builds on something else' {
        Get-BaseTag -DockerfileLine @('FROM mcr.microsoft.com/windows/nanoserver:ltsc2025') -WindowsVersion 2025 | Should -BeNullOrEmpty
    }

    It 'rejects a Windows version it doesn''t build' {
        { Get-BaseTag -DockerfileLine $script:gh -WindowsVersion 2016 } | Should -Throw
    }
}

Describe 'Test-Rebuild' {
    It 'builds every leg for a push, a pull request or a manual run' {
        Test-Rebuild -Reason all -CurrentBaseDigest $script:digestA -PublishedBaseDigest $script:digestA | Should -BeTrue
    }

    It 'rebuilds a leg on a dispatch that pushed its base tag, when the base digest moved' {
        Test-Rebuild -Reason dispatch -BaseTag 'zippy1981/nanoserver-base:ltsc2022-pwshlts' -DispatchedTag 'ltsc2022-pwshlts' `
            -PublishedBaseDigest $script:digestA -CurrentBaseDigest $script:digestB | Should -BeTrue
    }

    It 'leaves a leg alone on a dispatch that pushed other tags, such as the -pwsh (7.7) line' {
        Test-Rebuild -Reason dispatch -BaseTag 'zippy1981/nanoserver-base:ltsc2022-pwshlts' -DispatchedTag 'ltsc2022-pwsh7.7.1' `
            -PublishedBaseDigest $script:digestA -CurrentBaseDigest $script:digestB | Should -BeFalse
    }

    It 'leaves a leg alone when the base digest hasn''t changed, even if its tag was pushed again' {
        Test-Rebuild -Reason dispatch -BaseTag 'zippy1981/nanoserver-base:ltsc2022-pwshlts' -DispatchedTag 'ltsc2022-pwshlts' `
            -PublishedBaseDigest $script:digestA -CurrentBaseDigest $script:digestA | Should -BeFalse
    }

    It 'rebuilds on a scheduled run when the base has moved since the image was built' {
        Test-Rebuild -Reason schedule -PublishedBaseDigest $script:digestA -CurrentBaseDigest $script:digestB | Should -BeTrue
    }

    It 'leaves a leg alone on a scheduled run when the base hasn''t moved, or can''t be read' {
        Test-Rebuild -Reason schedule -PublishedBaseDigest $script:digestA -CurrentBaseDigest $script:digestA | Should -BeFalse
        Test-Rebuild -Reason schedule -PublishedBaseDigest $script:digestA -CurrentBaseDigest '' | Should -BeFalse
    }
}
