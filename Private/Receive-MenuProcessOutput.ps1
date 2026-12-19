# Returns the lines the command has printed since the last time this was called. It never
# waits for a line, so the screen keeps reacting to keys while the command is busy
function Receive-MenuProcessOutput
{
    Param(
        [PSCustomObject]$Runner
    )

    # a command that prints without stopping should not keep this going forever
    $taken = 0
    for ($i = 0; $i -lt $Runner.Readers.Count; $i++)
    {
        while ($null -ne $Runner.Readers[$i] -and $taken -lt 500)
        {
            if ($null -eq $Runner.Pending[$i]) { $Runner.Pending[$i] = $Runner.Readers[$i].ReadLineAsync() }
            if (-not $Runner.Pending[$i].IsCompleted) { break }

            $line = $null
            try { $line = $Runner.Pending[$i].Result } catch { }
            $Runner.Pending[$i] = $null

            # no line at all means the command has closed its output
            if ($null -eq $line)
            {
                $Runner.Readers[$i] = $null
                break
            }
            $line
            $taken++
        }
    }
}
