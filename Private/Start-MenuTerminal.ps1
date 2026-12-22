# Starts a command in a PowerShell of its own that runs on a pseudo console, so the command
# has a keyboard and a screen. Returns the console, and the screen that what the command
# shows has to be fed to.
#
# Returns nothing when the pseudo console cant be started. The command has not run then
# and can still be started with Start-MenuProcess
function Start-MenuTerminal
{
    Param(
        [string]$Command,
        [int]$Columns,
        [int]$Rows
    )

    if (-not (Initialize-MenuTerminal)) { return }

    $encoded = ConvertTo-EncodedMenuCommand -Command $Command
    # the same PowerShell as this one, so the command does what it would do when typed here
    $commandLine = "`"$((Get-Process -Id $PID).Path)`" -NoProfile -EncodedCommand $encoded"
    $folder = (Get-Location -PSProvider FileSystem).ProviderPath

    try
    {
        # 5000 rows that scrolled off the top can be scrolled back to
        $screen = New-Object -TypeName CliScrollMenu.TerminalScreen -ArgumentList $Columns, $Rows, 5000
        $console = [CliScrollMenu.PseudoConsole]::Start($commandLine, $folder, $Columns, $Rows)
    }
    catch
    {
        Write-Verbose -Message "The command gets no terminal: $_"
        return
    }

    [pscustomobject]@{
        Console = $console
        Screen  = $screen
    }
}
