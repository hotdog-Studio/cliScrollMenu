# Runs a command in a terminal inside the menu frame, so it can be typed to as well as
# watched. What the command draws goes where the menu items normally are, and for as long
# as it runs the keys go to the command.
#
# Returns what Invoke-MenuCommand gives back with -PassThru. Returns nothing when the
# terminal could not be started, the command has not run then
function Show-MenuTerminal
{
    Param(
        [string]$Command,
        [string]$Title
    )

    $esc = [char]27
    $terminal = $null
    # the line of the terminal on the first row, counted from the oldest line of its history
    $top = 0
    # how many rows of the history were gone the last time round
    $dropped = 0
    # stay on the live screen, until the user scrolls away from it
    $follow = $true
    $state = "running"
    $redraw = $true
    $lastSize = ""
    $lastCtrlC = [datetime]::MinValue
    # the command was told to end with a second ctrl+c
    $stopping = $false
    # the row of the window under everything that was drawn, 0 while nothing was
    $underFrame = 0
    $leave = $false

    # While this is on screen ctrl+c has to come in as a key. As the normal signal it would
    # stop the whole script and leave the command running
    $ctrlCBefore = Set-ControlCAsInput -Enabled $true
    try
    {
        while (-not $leave)
        {
            $size = Get-MenuSize
            if ("$($size.Width) $($size.Height)" -ne $lastSize)
            {
                # the window was resized, or this is the first time round
                $lastSize = "$($size.Width) $($size.Height)"
                $redraw = $true
            }

            # The terminal is as big as the middle of the frame, less the space next to the
            # border. That changes with the window, and when the footer gets more or fewer
            # rows. It is at least 2 columns because some characters are that wide
            $columns = [Math]::Max(2, $size.Width - 4)
            $rows = [Math]::Max(1, (Get-FrameLayout -Width $size.Width -Height ($size.Height - 4)).ItemRows)
            if (-not $terminal)
            {
                $terminal = Start-MenuTerminal -Command $Command -Columns $columns -Rows $rows
                if (-not $terminal) { return }
            }
            elseif ($terminal.Screen.Columns -ne $columns -or $terminal.Screen.Rows -ne $rows)
            {
                $terminal.Screen.Resize($columns, $rows)
                $terminal.Console.Resize($columns, $rows)
                $redraw = $true
            }
            $console = $terminal.Console
            $screen = $terminal.Screen

            $text = $console.Read(65536)
            if ($text.Length -gt 0)
            {
                $screen.Feed($text)
                # a command can ask the terminal something, where the cursor is for example,
                # and then waits for the answer
                $reply = $screen.TakeReplies()
                if ($reply.Length -gt 0) { $console.Write($reply) }
                $redraw = $true
            }

            # A full history lets go of its oldest row for every new one, and each time all
            # the lines that are left move up one. The view moves with them, so it stays on
            # the same text for as long as that text is there
            $gone = $screen.DroppedCount - $dropped
            if ($gone -gt 0)
            {
                $dropped = $screen.DroppedCount
                $top = [int][Math]::Max(0, $top - $gone)
            }

            if ($state -eq "running" -and $console.HasExited -and $console.OutputEnded)
            {
                $state = "finished"
                if ($stopping) { $state = "stopped" }
                $redraw = $true
            }

            # only draw when there is something new to see
            if ($redraw)
            {
                $lastTop = $screen.HistoryCount
                if ($follow) { $top = $lastTop }
                $top = [Math]::Max(0, [Math]::Min($top, $lastTop))

                $lineCount = $screen.LineCount
                $emptyText = ""
                if ($state -ne "running" -and $lineCount -eq 0) { $emptyText = "[No output]" }
                $frame = Get-TerminalFrame -Title $Title -Screen $screen -Top $top -EmptyText $emptyText -Width $size.Width -Height ($size.Height - 4)

                $hint = "Running... SHIFT+PGUP/PGDN to scroll, CTRL+C twice to stop"
                if ($stopping) { $hint = "It has not stopped yet. CTRL+C twice to try again" }
                if ($state -eq "finished") { $hint = "Finished (exit code $($console.ExitCode)). UP/DOWN to scroll, ENTER to return" }
                if ($state -eq "stopped") { $hint = "Stopped with CTRL+C. UP/DOWN to scroll, ENTER to return" }
                $status = ""
                if ($lineCount -gt 0)
                {
                    $last = [Math]::Min($top + $rows, $lineCount)
                    $status = "Lines $([Math]::Min($top + 1, $last)) to $last of $lineCount"
                }

                # The cursor is shown where the command has it, but only while typing goes
                # there. 0 leaves it hidden
                $cursorRow = 0
                $cursorColumn = 0
                if ($state -eq "running" -and $follow -and $screen.CursorVisible)
                {
                    $cursorRow = $frame.BodyRow + $screen.CursorRow + 1
                    $cursorColumn = $screen.CursorColumn + 3
                }

                $drawing = ConvertTo-MenuScreen -Lines $frame.Lines -Hint $hint -Status $status -Width $size.Width -WindowWidth $size.WindowWidth -ClearBelow -CursorRow $cursorRow -CursorColumn $cursorColumn
                # the frame, the hint and the status
                $underFrame = @($frame.Lines).Count + 3
                Write-MenuScreen -Text $drawing
                $redraw = $false
            }

            # Not more than 100 keys in one go. Something big that gets pasted would otherwise
            # keep the screen from being drawn until all of it is through
            $taken = 0
            while ($taken -lt 100 -and -not $leave -and (Test-MenuKeyAvailable))
            {
                $key = Read-MenuKey -KeyInfo
                $taken++
                $shift = [bool]($key.Modifiers -band [ConsoleModifiers]::Shift)
                $alt = [bool]($key.Modifiers -band [ConsoleModifiers]::Alt)
                $control = [bool]($key.Modifiers -band [ConsoleModifiers]::Control)
                $ctrlC = $key.Key -eq "C" -and $control -and -not $alt

                if ($state -ne "running")
                {
                    # the command has ended, the keys are for this screen now
                    if ($ctrlC -or $key.Key -eq "Enter" -or $key.Key -eq "Escape")
                    {
                        $leave = $true
                        continue
                    }

                    if ($key.Key -eq "UpArrow") { $top = $top - 1 }
                    elseif ($key.Key -eq "DownArrow") { $top = $top + 1 }
                    elseif ($key.Key -eq "PageUp") { $top = $top - $rows }
                    elseif ($key.Key -eq "PageDown") { $top = $top + $rows }
                    elseif ($key.Key -eq "Home") { $top = 0 }
                    elseif ($key.Key -eq "End") { $top = $screen.HistoryCount }
                    else { continue }
                }
                elseif ($shift -and $key.Key -eq "PageUp")
                {
                    $top = $top - $rows
                }
                elseif ($shift -and $key.Key -eq "PageDown")
                {
                    $top = $top + $rows
                }
                elseif ($ctrlC -and ((Get-Date) - $lastCtrlC).TotalSeconds -le 2)
                {
                    # it had its chance with the first one. This ends it and what it started
                    $console.Kill()
                    $stopping = $true
                    # Windows can take its time over that, or not do it at all
                    if ($console.HasExited) { $state = "stopped" }
                    $redraw = $true
                    continue
                }
                else
                {
                    $send = ConvertTo-TerminalKey -Key $key
                    if ($ctrlC)
                    {
                        $send = [string][char]3
                        $lastCtrlC = Get-Date
                    }
                    if ($send.Length -eq 0) { continue }

                    # what is typed goes where the command is, so show that
                    if (-not $follow)
                    {
                        $follow = $true
                        $redraw = $true
                    }
                    $console.Write($send)
                    continue
                }

                # only the keys that scroll get here
                $top = [Math]::Max(0, [Math]::Min($top, $screen.HistoryCount))
                # back on the live screen it follows the command again
                $follow = $top -ge $screen.HistoryCount
                $redraw = $true
            }

            # this loop goes round 20 times a second when nothing is happening
            if ($taken -eq 0 -and $text.Length -eq 0) { Start-Sleep -Milliseconds 50 }
        }
    }
    finally
    {
        if ($terminal)
        {
            # also when the screen gets interrupted, the command does not stay behind
            $terminal.Console.Dispose()
        }
        Set-ControlCAsInput -Enabled $ctrlCBefore | Out-Null
        # The command can have left a colour switched on or the cursor switched off. And
        # when this ends on an error the cursor can still be where the command had it, what
        # gets printed next should go under the frame and not in it
        $below = ""
        if ($underFrame -gt 0 -and -not $leave) { $below = "$esc[$underFrame;1H" }
        if ($terminal) { Write-MenuScreen -Text "$esc[0m$below$esc[?25h" }
    }

    [pscustomobject]@{
        Command  = $Command
        Output   = $terminal.Screen.GetText()
        ExitCode = $terminal.Console.ExitCode
        Stopped  = $state -eq "stopped"
    }
}
