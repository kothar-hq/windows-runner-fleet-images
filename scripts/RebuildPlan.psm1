<#
.SYNOPSIS
Decides which image legs to rebuild when a nanoserver-base is published (OP-0003).
.DESCRIPTION
The callers' plan job asks these functions which Windows versions to build. A leg rebuilds on a base dispatch only when
one of its Dockerfile's base tags was pushed and the base's digest is not the one its published image was built on.
A scheduled run compares digests for every leg, so a dispatch that was missed still gets picked up. A push, a pull
request or a manual run builds every version, as before.
#>
Set-StrictMode -Version Latest

function Get-BaseTag {
    <#
    .SYNOPSIS
    The zippy1981/nanoserver-base tags a Dockerfile builds on for one Windows version, in the order they appear.
    The first one is the image's ARG BASE_IMAGE, the base its published labels record.
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)] [AllowEmptyString()] [string[]] $DockerfileLine,
        [Parameter(Mandatory)] [ValidateSet('2019', '2022', '2025')] [string] $WindowsVersion
    )
    $tags = foreach ($line in $DockerfileLine) {
        if ($line -match '^(?:ARG BASE_IMAGE=|FROM\s+)(?:--\S+\s+)*(zippy1981/nanoserver-base:[^\s]+)') {
            $Matches[1] -replace '\$\{WINDOWS_VERSION\}', $WindowsVersion
        }
    }
    @($tags | Select-Object -Unique)
}

function Test-Rebuild {
    <#
    .SYNOPSIS
    Whether a Windows version's leg rebuilds, for the reason the workflow started.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [ValidateSet('all', 'dispatch', 'schedule')] [string] $Reason,
        [string[]] $BaseTag = @(),
        [string[]] $DispatchedTag = @(),
        [string] $PublishedBaseDigest,
        [string] $CurrentBaseDigest
    )
    switch ($Reason) {
        'all' { return $true }
        'dispatch' {
            # A tag that wasn't pushed doesn't change this image
            # The dispatch names tags (ltsc2022-pwshlts), the Dockerfile names references (zippy1981/nanoserver-base:ltsc2022-pwshlts)
            $pushed = @($BaseTag | ForEach-Object { $_ -replace '^.*:', '' } | Where-Object { $_ -in $DispatchedTag })
            if (-not $pushed) { return $false }
            return ($CurrentBaseDigest -ne $PublishedBaseDigest)
        }
        'schedule' {
            if (-not $CurrentBaseDigest) { return $false }
            return ($CurrentBaseDigest -ne $PublishedBaseDigest)
        }
    }
}

Export-ModuleMember -Function Get-BaseTag, Test-Rebuild
