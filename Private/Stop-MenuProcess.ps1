# Ends the command and the programs it started
function Stop-MenuProcess
{
    Param(
        [PSCustomObject]$Runner
    )

    $process = $Runner.Process
    if ($process.HasExited) { return }

    try
    {
        if ($PSVersionTable.PSVersion.Major -ge 6)
        {
            $process.Kill($true)
        }
        else
        {
            # Windows PowerShell can only end the one process, taskkill takes the programs
            # it started with it
            $null = & taskkill.exe /PID $process.Id /T /F 2>&1
        }
    }
    catch
    {
        # it ended by itself in the meantime, which is fine
        Write-Verbose -Message "Stopping the command: $_"
    }
    $process.WaitForExit(5000) | Out-Null
}
