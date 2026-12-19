# Starts a command in a PowerShell of its own and returns what the other MenuProcess
# functions need to follow it. The command gets no window and no keyboard, and what it
# prints is not written anywhere. That has to be collected with Receive-MenuProcessOutput
function Start-MenuProcess
{
    Param(
        [string]$Command
    )

    # PowerShell on its own only ever exits with 0 or 1, so pass on the exit code of the
    # last program the command ran
    $script = @"
`$ProgressPreference = 'SilentlyContinue'
& { $Command }
`$worked = `$?
if (`$null -ne `$LASTEXITCODE) { exit `$LASTEXITCODE }
if (-not `$worked) { exit 1 }
"@
    # encoded, so quotes in the command dont have to survive a command line
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($script))

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    # the same PowerShell as this one, so the command does what it would do when typed here
    $startInfo.FileName = (Get-Process -Id $PID).Path
    $startInfo.Arguments = "-NoProfile -NonInteractive -OutputFormat Text -EncodedCommand $encoded"
    $startInfo.WorkingDirectory = (Get-Location -PSProvider FileSystem).ProviderPath
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true

    $process = [System.Diagnostics.Process]::Start($startInfo)
    # nobody is going to type anything. A program that asks for input gets told there is none
    $process.StandardInput.Close()

    [pscustomobject]@{
        Process  = $process
        # what it prints and what it prints as errors. A reader is set to $null when it has
        # nothing more to give, Pending is the line that is being waited for
        Readers  = @($process.StandardOutput, $process.StandardError)
        Pending  = @($null, $null)
        ExitCode = $null
    }
}
