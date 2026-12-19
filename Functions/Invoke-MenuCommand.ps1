function Invoke-MenuCommand
{
<#
.Synopsis
    Run a command and show what it prints inside the menu frame.
.DESCRIPTION
    Runs a command in a PowerShell process of its own and shows its output where the
    menu items normally are. The output can be scrolled with the arrow keys, also while
    the command is still running.

    Ctrl+C stops the command and the programs it started, and not your script. When the
    command has finished or was stopped, its output stays on screen until enter is pressed.

    The command can be anything that can be typed at the prompt: a program, a cmdlet or a
    script. Because it runs in a new process it does not see the variables and functions
    of your script, and it can not ask the user for input.
.PARAMETER Command
    The command to run, as text or as a script block.
.PARAMETER Title
    Shown at the top of the frame. Defaults to the command.
.PARAMETER PassThru
    Return an object with the Output, the ExitCode and if the command was Stopped.
    Without it nothing is returned.
.EXAMPLE
    Invoke-MenuCommand -Command "ping -n 10 localhost"
.EXAMPLE
    New-MenuItem -Name Pull -DisplayName "Update the repo" -DisableConfirm -MenuName Main -Action {
        Invoke-MenuCommand -Command { git pull } -Title "git pull"
    }
.NOTES
    NAME: Invoke-MenuCommand
    KEYWORDS: General scripting Controller Menu
#>
    [CmdletBinding()]
    Param
    (
        [Parameter(Mandatory, Position = 0)]
        [string]
        $Command
        ,
        [string]
        $Title
        ,
        [switch]
        $PassThru
    )

    $esc = [char]27
    if (-not $Title) { $Title = ($Command -replace '\s+', ' ').Trim() }

    $lines = New-Object System.Collections.ArrayList
    # a command that never stops printing should not eat all the memory, the oldest lines go first
    $maxLines = 5000
    $top = 0
    $rows = 1
    # stay on the last line while new output comes in, until the user scrolls away from it
    $follow = $true
    $state = "running"
    $redraw = $true
    $lastSize = ""
    $runner = $null

    # While this is on screen ctrl+c has to come in as a key. As the normal signal it would
    # stop the whole script and leave the command running
    $ctrlCBefore = Set-ControlCAsInput -Enabled $true
    try
    {
        $runner = Start-MenuProcess -Command $Command

        while ($true)
        {
            foreach ($line in @(Receive-MenuProcessOutput -Runner $runner))
            {
                # colour codes and tabs would put the border in the wrong place
                $text = "$line" -replace "$esc\[[0-9;?]*[a-zA-Z]", "" -replace "`t", "    " -replace "[\x00-\x1f]", ""
                $lines.Add($text) | Out-Null
                $redraw = $true
            }
            if ($lines.Count -gt $maxLines)
            {
                $tooMany = $lines.Count - $maxLines
                $lines.RemoveRange(0, $tooMany)
                $top = [Math]::Max(0, $top - $tooMany)
            }

            if ($state -eq "running" -and (Test-MenuProcessDone -Runner $runner))
            {
                $state = "finished"
                $redraw = $true
            }

            $size = Get-MenuSize
            if ("$($size.Width) $($size.Height)" -ne $lastSize)
            {
                # the window was resized
                $lastSize = "$($size.Width) $($size.Height)"
                $redraw = $true
            }

            # only draw when there is something new to see, this loop goes round 20 times a second
            if ($redraw)
            {
                if ($follow) { $top = $lines.Count }
                $emptyText = if ($state -eq "running") { "[No output yet]" } else { "[No output]" }
                $frame = Get-OutputFrame -Title $Title -Lines $lines -Top $top -EmptyText $emptyText -Width $size.Width -Height ($size.Height - 4)
                $top = $frame.Top
                $rows = $frame.ItemRows

                $hint = "Running... UP/DOWN to scroll, CTRL+C to stop"
                if ($state -eq "finished") { $hint = "Finished (exit code $($runner.ExitCode)). UP/DOWN to scroll, ENTER to return" }
                if ($state -eq "stopped") { $hint = "Stopped with CTRL+C. UP/DOWN to scroll, ENTER to return" }
                $status = ""
                if ($lines.Count -gt 0) { $status = "Lines $($top + 1) to $([Math]::Min($top + $rows, $lines.Count)) of $($lines.Count)" }

                $screen = ConvertTo-MenuScreen -Lines $frame.Lines -Hint $hint -Status $status -Width $size.Width -WindowWidth $size.WindowWidth -ClearBelow
                Write-MenuScreen -Text $screen
                $redraw = $false
            }

            if (-not (Test-MenuKeyAvailable))
            {
                Start-Sleep -Milliseconds 50
                continue
            }
            $key = Read-MenuKey -AllowCtrlC

            if ($key -eq "CtrlC")
            {
                # on a command that has already ended its the same as enter
                if ($state -ne "running") { break }

                Stop-MenuProcess -Runner $runner
                $state = "stopped"
                $redraw = $true
                continue
            }
            if ($key -eq "Enter" -or $key -eq "Escape")
            {
                # not while the command runs, a key pressed too soon would hide what it is still doing
                if ($state -ne "running") { break }
                continue
            }

            $lastTop = [Math]::Max(0, $lines.Count - $rows)
            if ($key -eq "UpArrow") { $top = $top - 1 }
            elseif ($key -eq "DownArrow") { $top = $top + 1 }
            elseif ($key -eq "PageUp") { $top = $top - $rows }
            elseif ($key -eq "PageDown") { $top = $top + $rows }
            elseif ($key -eq "Home") { $top = 0 }
            elseif ($key -eq "End") { $top = $lastTop }
            else { continue }

            $top = [Math]::Max(0, [Math]::Min($top, $lastTop))
            # back on the last line it follows the output again
            $follow = $top -ge $lastTop
            $redraw = $true
        }
    }
    finally
    {
        # also when the screen gets interrupted, dont leave the command running in the background
        if ($runner -and $state -eq "running") { Stop-MenuProcess -Runner $runner }
        Set-ControlCAsInput -Enabled $ctrlCBefore | Out-Null
        Write-MenuScreen -Text "$esc[?25h"
    }

    if ($PassThru)
    {
        [pscustomobject]@{
            Command  = $Command
            Output   = $lines.ToArray()
            ExitCode = $runner.ExitCode
            Stopped  = $state -eq "stopped"
        }
    }
}
