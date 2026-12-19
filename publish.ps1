[cmdletbinding()]
Param(
    [string]
    $APIkey = $env:PSGALLERY_API_KEY
    ,
    [string]
    $Folder
)

# Publishes the module that build.ps1 put in Release\CliScrollMenu to the PowerShell Gallery.
# The key can be given with -APIkey or in the PSGALLERY_API_KEY environment variable.
# The environment variable keeps it out of the command history and out of build logs.
#
# -Folder publishes to that folder and not to the Gallery. Nothing leaves the machine and
# it needs no key, so its a way to check that publishing works. Jenkins does it on every build.

$ErrorActionPreference = "Stop"

$modulePath = Join-Path -Path $PSScriptRoot -ChildPath Release | Join-Path -ChildPath CliScrollMenu

if (-not (Test-Path -Path $modulePath))
{
    throw "Nothing to publish in $modulePath, run build.ps1 first"
}

$version = (Test-ModuleManifest -Path (Join-Path -Path $modulePath -ChildPath CliScrollMenu.psd1)).Version
if ($version -eq [version]"0.0.0")
{
    throw "The module in $modulePath still has the placeholder version 0.0.0, build it with build.ps1 -Version"
}

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# PowerShellGet asks before it installs the NuGet provider, and on a build server there is nobody to answer
$nuget = Get-PackageProvider -ListAvailable -Name NuGet -ErrorAction SilentlyContinue | Where-Object { $_.Version -ge [version]"2.8.5.201" }
if (-not $nuget)
{
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
}

# The PowerShellGet that comes with Windows (1.0.0.1) pushes the package with a NuGet.exe it downloads itself,
# version 2.8. That one can not do TLS 1.2 and the Gallery accepts nothing older, so it gets a newer one in the
# place where it looks. PowerShellGet 2 and up fetch a new enough one on their own
if ((Get-Command -Name Publish-Module).Version -lt [version]"2.0")
{
    $psGetFolder = "Microsoft\Windows\PowerShell\PowerShellGet"
    $nugetExe = Join-Path -Path $env:ProgramData -ChildPath $psGetFolder | Join-Path -ChildPath NuGet.exe
    if (-not (Test-Path -Path $nugetExe))
    {
        $nugetExe = Join-Path -Path $env:LOCALAPPDATA -ChildPath $psGetFolder | Join-Path -ChildPath NuGet.exe
    }
    if (-not (Test-Path -Path $nugetExe) -or (Get-Command -Name $nugetExe).Version -lt [version]"4.1.0")
    {
        $null = New-Item -Path (Split-Path -Path $nugetExe) -ItemType Directory -Force
        Invoke-WebRequest -Uri https://dist.nuget.org/win-x86-commandline/v8.0.1/nuget.exe -OutFile $nugetExe -UseBasicParsing
    }
}

if ($Folder)
{
    $null = New-Item -Path $Folder -ItemType Directory -Force
    $Folder = (Resolve-Path -Path $Folder).Path

    # the folder has to be a repository for as long as the publish takes
    $repository = "CliScrollMenuTrial$PID"
    Register-PSRepository -Name $repository -SourceLocation $Folder -PublishLocation $Folder -InstallationPolicy Trusted
    try
    {
        # a folder does not check the key, but old versions of PowerShellGet want one anyway
        Publish-Module -Path $modulePath -Repository $repository -NuGetApiKey "none" -Force -ErrorAction Stop
    }
    finally
    {
        Unregister-PSRepository -Name $repository
    }

    $package = Join-Path -Path $Folder -ChildPath "CliScrollMenu.$version.nupkg"
    if (-not (Test-Path -Path $package)) { throw "Publishing did not leave $package behind" }

    Write-Output "Published CliScrollMenu $version to $Folder"
    return
}

if ([string]::IsNullOrEmpty($APIkey))
{
    throw "No API key. Use -APIkey or set the PSGALLERY_API_KEY environment variable"
}

if (-not (Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue))
{
    Register-PSRepository -Default
}

# A version on the Gallery can not be replaced. When a build gets run again for one that
# is already there, there is nothing left to do
if (Find-Module -Name CliScrollMenu -RequiredVersion $version -Repository PSGallery -ErrorAction SilentlyContinue)
{
    Write-Output "CliScrollMenu $version is already on the PowerShell Gallery"
    return
}

# The $ErrorActionPreference above does not reach the functions in PowerShellGet. Without -ErrorAction Stop
# a failed publish only writes its error and the script carries on as if it worked
Publish-Module -Path $modulePath -Repository PSGallery -NuGetApiKey $APIkey -Force -ErrorAction Stop
Write-Output "Published CliScrollMenu $version to the PowerShell Gallery"
