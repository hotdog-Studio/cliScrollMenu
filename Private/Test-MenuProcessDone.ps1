# True when the command has ended and everything it printed has been collected. From
# then on its exit code is in ExitCode
function Test-MenuProcessDone
{
    Param(
        [PSCustomObject]$Runner
    )

    if (-not $Runner.Process.HasExited) { return $false }
    if ($null -ne $Runner.Readers[0] -or $null -ne $Runner.Readers[1]) { return $false }

    $Runner.ExitCode = $Runner.Process.ExitCode
    $true
}
