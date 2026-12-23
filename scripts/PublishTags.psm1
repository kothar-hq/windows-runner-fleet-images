<#
.SYNOPSIS
The Docker Hub tag names for a published image (OP-0002), used by Publish-Image.ps1 and its tests.
#>
Set-StrictMode -Version Latest

function Get-PublishTag {
    <#
    .SYNOPSIS
    The Docker Hub tags for one published image, in the order they're pushed (ADR OP-0002).
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)] [ValidateSet('2019', '2022', '2025')] [string] $WindowsVersion,
        [Parameter(Mandatory)] [ValidatePattern('^\d+\.\d+$')] [string] $OsBuild,
        [Parameter(Mandatory)] [ValidatePattern('^[0-9a-f]{40}$')] [string] $Revision,
        [Parameter(Mandatory)] [datetime] $Date
    )
    $sha7 = $Revision.Substring(0, 7)
    $osBuildTag = "$WindowsVersion-$OsBuild"
    @(
        $WindowsVersion
        $osBuildTag
        "$WindowsVersion-$($Date.ToUniversalTime().ToString('yyyy-MM'))"
        "$osBuildTag-$sha7"
    )
}

function Get-OsBuild {
    <#
    .SYNOPSIS
    The OS build of an image's version: the last two parts, for example 10.0.20348.2100 -> 20348.2100.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [ValidatePattern('^\d+(\.\d+){2,3}$')] [string] $OsVersion)
    ($OsVersion -split '\.')[-2..-1] -join '.'
}

function Get-ImageLabel {
    <#
    .SYNOPSIS
    The OCI labels Publish-Image.ps1 adds, in the order it adds them (OP-0002).
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param(
        [Parameter(Mandatory)] [string] $Repository,
        [Parameter(Mandatory)] [string] $RepositoryUrl,
        [Parameter(Mandatory)] [ValidatePattern('^[0-9a-f]{40}$')] [string] $Revision,
        [Parameter(Mandatory)] [datetime] $Created,
        [Parameter(Mandatory)] [string] $Description,
        [Parameter(Mandatory)] [string] $Context,
        [Parameter(Mandatory)] [string] $BaseImage,
        [Parameter(Mandatory)] [ValidatePattern('^sha256:[0-9a-f]{64}$')] [string] $BaseDigest
    )
    [ordered]@{
        'org.opencontainers.image.revision' = $Revision
        'org.opencontainers.image.source' = $RepositoryUrl
        'org.opencontainers.image.created' = $Created.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        'org.opencontainers.image.title' = ($Repository -split '/')[-1]
        'org.opencontainers.image.description' = $Description
        'org.opencontainers.image.documentation' = "$RepositoryUrl/blob/$Revision/$Context/README.md"
        'org.opencontainers.image.url' = "https://hub.docker.com/r/$Repository"
        'org.opencontainers.image.base.name' = $BaseImage
        'org.opencontainers.image.base.digest' = $BaseDigest
    }
}

Export-ModuleMember -Function Get-PublishTag, Get-OsBuild, Get-ImageLabel
