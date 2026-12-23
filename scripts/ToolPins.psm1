<#
.SYNOPSIS
Reads and rewrites the pins in the image Dockerfiles, and parses upstream version strings, for Update-ToolPin.ps1.
#>
Set-StrictMode -Version Latest

function Get-PinValue([string] $Text, [string] $Name) {
    if ($Text -notmatch "(?m)^[ \t]*$([regex]::Escape($Name))=(\S+)[ \t]*\\?[ \t\r]*$") { throw "$Name isn't pinned" }
    $Matches[1]
}

function Convert-PinValue([string] $Text, [string] $Name, [string] $Value) {
    $pattern = "(?m)^([ \t]*)$([regex]::Escape($Name))=\S+([ \t]*\\?[ \t\r]*)$"
    if (-not [regex]::IsMatch($Text, $pattern)) { throw "$Name isn't pinned" }
    [regex]::Replace($Text, $pattern, { param($m) "$($m.Groups[1].Value)$Name=$Value$($m.Groups[2].Value)" }, 'None')
}

function Get-MinGitVersionFromTag([string] $Tag) {
    # v2.56.1.windows.2 -> 2.56.1.2, which is MinGit's own version and its asset name's
    if ($Tag -notmatch '^v(\d+\.\d+\.\d+)\.windows\.(\d+)$') { throw "MinGit tag '$Tag' isn't vX.Y.Z.windows.N" }
    "$($Matches[1]).$($Matches[2])"
}

function Get-NewestDockerVersion([string] $IndexHtml) {
    # download.docker.com lists the static CLI zips; the newest stable one is the highest version
    $versions = [regex]::Matches($IndexHtml, 'docker-(\d+\.\d+\.\d+)\.zip') | ForEach-Object { [version]$_.Groups[1].Value }
    if (-not $versions) { throw 'no docker CLI zips in the download index' }
    ($versions | Sort-Object -Descending | Select-Object -First 1).ToString()
}

Export-ModuleMember -Function Get-PinValue, Convert-PinValue, Get-MinGitVersionFromTag, Get-NewestDockerVersion
