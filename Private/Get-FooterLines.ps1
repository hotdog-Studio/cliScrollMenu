# Turns FooterText and the $global:Display hashtable into the rows for the footer box.
# The values go next to each other like "| name: value | name: value |" and carry on
# on a new row when the next one does not fit
function Get-FooterLines
{
    Param(
        [int]$Width,
        [int]$MaxLines
    )

    $lines = New-Object System.Collections.ArrayList
    if ($script:MenuOptions.FooterText)
    {
        $lines.Add($script:MenuOptions.FooterText) | Out-Null
    }

    $display = $global:Display
    if ($display -is [System.Collections.IDictionary] -and $display.Count -gt 0)
    {
        # A normal hashtable hands its keys back in any old order, sort them so the footer
        # looks the same every time. An [ordered] one stays the way it was written
        $keys = @($display.Keys)
        if ($display -isnot [System.Collections.Specialized.OrderedDictionary]) { $keys = $keys | Sort-Object }

        # room for text between the "| " and " |" of a row
        $room = [Math]::Max(1, $Width - 4)
        $currentLine = ""
        foreach ($key in $keys)
        {
            $part = "${key}: $($display[$key])" -replace '\s+', ' '

            # too long for a row of its own, fill whole rows with it until the rest fits
            while ($part.Length -gt $room)
            {
                if ($currentLine)
                {
                    $lines.Add("$currentLine |") | Out-Null
                    $currentLine = ""
                }
                $lines.Add("| " + $part.Substring(0, $room) + " |") | Out-Null
                $part = $part.Substring($room)
            }
            if ($part.Length -eq 0) { continue }

            # If adding the next part would go over the width start a new row
            if ($currentLine -and ($currentLine.Length + 3 + $part.Length) -gt ($room + 2))
            {
                $lines.Add("$currentLine |") | Out-Null
                $currentLine = ""
            }
            $currentLine = if ($currentLine) { "$currentLine | $part" } else { "| $part" }
        }
        if ($currentLine) { $lines.Add("$currentLine |") | Out-Null }
    }

    # the footer box always has at least one row, even when its empty
    if ($lines.Count -eq 0) { return "" }

    if ($MaxLines -gt 0 -and $lines.Count -gt $MaxLines)
    {
        # more than there is room for, keep what fits and show that there was more
        $lines.RemoveRange($MaxLines, $lines.Count - $MaxLines)
        $last = $lines[$MaxLines - 1]
        $end = "..."
        if ($last.StartsWith("| "))
        {
            $last = $last -replace ' \|$', ''
            $end = "... |"
        }
        if ($last.Length -gt $Width - 6) { $last = $last.Substring(0, [Math]::Max(0, $Width - 6)) }
        $lines[$MaxLines - 1] = $last + $end
    }

    $lines
}
