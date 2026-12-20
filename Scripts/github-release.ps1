[cmdletbinding()]
Param(
    [Parameter(Mandatory)]
    [System.Version]
    $Version
    ,
    [string]
    $Token = $env:GITHUB_TOKEN
    ,
    [string]
    $Package
    ,
    [string]
    $Repository = "hotdog-Studio/cliScrollMenu"
)

# Makes the GitHub release of the tag v<Version>: a link to that version on the PowerShell Gallery,
# the notes GitHub writes from the merged pull requests, and the package as a download.
# Jenkins runs it after publish.ps1. For a release that is already there it only adds the
# package when that is missing, so it can be run again.
#
# The token comes from -Token or the GITHUB_TOKEN environment variable and is never printed.
# The package is the one publish.ps1 -Folder Release\trial leaves behind.
#
# Exit code 3 means GitHub refused the token (401, 403 or 404). Jenkins skips the release then
# and does not fail the build, the tag and the Gallery version are the release.

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrEmpty($Token))
{
    throw "No token. Use -Token or set the GITHUB_TOKEN environment variable"
}

if (-not $Package)
{
    $Package = Join-Path -Path $PSScriptRoot -ChildPath "..\Release\trial\CliScrollMenu.$Version.nupkg"
}
if (-not (Test-Path -Path $Package))
{
    throw "No package in $Package, run publish.ps1 -Folder Release\trial first"
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$api = "https://api.github.com/repos/$Repository"
$tag = "v$Version"
$headers = @{ Authorization = "Bearer $Token"; Accept = "application/vnd.github+json" }

# gives nothing back when GitHub says 404, so that "not there" is not an error
function Get-FromGitHub
{
    Param([string]$Uri)

    try
    {
        Invoke-RestMethod -Uri $Uri -Headers $headers
    }
    catch
    {
        if ([int]$_.Exception.Response.StatusCode -ne 404) { throw }
    }
}

try
{
    # GitHub makes the tag when it is asked for a release of one that is not there. A tag is what
    # the next version gets counted from (Scripts\ci-version.sh), so only Jenkins should make them
    if (-not (Get-FromGitHub -Uri "$api/git/ref/tags/$tag"))
    {
        throw "The tag $tag is not on GitHub, there is nothing to make a release of"
    }

    $release = Get-FromGitHub -Uri "$api/releases/tags/$tag"
    if (-not $release)
    {
        $notes = @'
Install it from the [PowerShell Gallery](https://www.powershellgallery.com/packages/CliScrollMenu/{0}):

    Install-Module -Name CliScrollMenu -RequiredVersion {0}
'@ -f $Version

        $body = @{
            tag_name = $tag
            name = "CliScrollMenu $Version"
            body = $notes
            generate_release_notes = $true
        } | ConvertTo-Json
        $release = Invoke-RestMethod -Method Post -Uri "$api/releases" -Headers $headers -ContentType "application/json" -Body $body
    }

    $name = Split-Path -Path $Package -Leaf
    if ($release.assets.name -notcontains $name)
    {
        # upload_url ends in {?name,label}, a description of the parameters it takes
        $upload = ($release.upload_url -replace "\{.*$", "") + "?name=$name"
        $null = Invoke-RestMethod -Method Post -Uri $upload -Headers $headers -ContentType "application/octet-stream" -InFile $Package
    }

    Write-Output "GitHub release ${tag}: $($release.html_url)"
}
catch
{
    $status = [int]$_.Exception.Response.StatusCode
    if ($status -in 401, 403, 404)
    {
        Write-Output "GitHub refused the token ($status), no release of $tag was made"
        exit 3
    }
    throw
}
