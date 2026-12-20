[cmdletbinding()]
Param(
    [string]$ModuleName = 'CliScrollMenu'
    ,
    [System.Version]$Version
    ,
    [string]$TestResultPath
    ,
    [switch]$SkipTests
)

# Runs the tests and then copies the files that make up the module to Release\CliScrollMenu.
# That folder is what publish.ps1 publishes. Only the files a user of the module needs go
# in there, so no Scripts, Tests or build files.
#
# The psd1 in git has 0.0.0 as its version. The real one comes from the git tags (see
# Scripts\ci-version.sh) and Jenkins hands it over with -Version, which puts it in the copy
# in Release and leaves the psd1 here alone.
#
# -TestResultPath writes the test results to that file as JUnit XML, for Jenkins to show.

$f = $MyInvocation.InvocationName
$releasePath = Join-Path -Path $PSScriptRoot -ChildPath Release | Join-Path -ChildPath $ModuleName

if (-not $SkipTests)
{
    Write-Verbose -Message "$f - Running tests"
    Import-Module -Name Pester -MinimumVersion 5.0

    $pester = New-PesterConfiguration
    $pester.Run.Path = Join-Path -Path $PSScriptRoot -ChildPath Tests
    $pester.Run.PassThru = $true
    if ($TestResultPath)
    {
        $null = New-Item -Path (Split-Path -Path $TestResultPath -Parent) -ItemType Directory -Force
        $pester.TestResult.Enabled = $true
        $pester.TestResult.OutputFormat = "JUnitXml"
        $pester.TestResult.OutputPath = $TestResultPath
    }
    $testResult = Invoke-Pester -Configuration $pester

    if ($testResult.Result -ne "Passed")
    {
        throw "$f - $($testResult.FailedCount) tests failed, not building"
    }
}

# from here on anything that goes wrong should stop the build
$ErrorActionPreference = "Stop"

Write-Verbose -Message "$f - Copying module files to $releasePath"
if (Test-Path -Path $releasePath)
{
    Write-Verbose -Message "$f - Removing previous build"
    Remove-Item -Path $releasePath -Recurse -Force
}
$null = New-Item -Path $releasePath -ItemType Directory

foreach ($item in "$ModuleName.psd1", "$ModuleName.psm1", "Functions", "Private", "LICENSE", "README.md")
{
    Write-Verbose -Message "$f -  Adding $item"
    Copy-Item -Path (Join-Path -Path $PSScriptRoot -ChildPath $item) -Destination $releasePath -Recurse
}

$manifestPath = Join-Path -Path $releasePath -ChildPath "$ModuleName.psd1"

if ($Version)
{
    Write-Verbose -Message "$f - Setting version to $Version"
    $manifest = Get-Content -Path $manifestPath -Raw
    $manifest = $manifest -replace "ModuleVersion = '[^']*'", "ModuleVersion = '$Version'"
    # the Gallery shows the release notes, so point them at the GitHub release of this version
    $manifest = $manifest -replace "(ReleaseNotes = '[^']*/releases)'", "`$1/tag/v$Version'"
    Set-Content -Path $manifestPath -Value $manifest -Encoding UTF8 -NoNewline
}

# check that what ended up in Release is a module that loads
$module = Test-ModuleManifest -Path $manifestPath
Write-Output "Built $($module.Name) $($module.Version) in $releasePath"
