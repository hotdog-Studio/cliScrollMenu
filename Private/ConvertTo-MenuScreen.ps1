# Turns the rows of a frame into one string, with the colours and the cursor moves in it
# as escape codes, so the whole screen can be written in one go. One write for a frame
# is a lot quicker than a Write-Host for every row
#
# CursorRow and CursorColumn are for a frame with something in it that waits for typing.
# The cursor is shown there then, counted in cells of the window from 1
function ConvertTo-MenuScreen
{
    Param(
        [object[]]$Lines,
        [string]$Hint,
        [string]$Status,
        [int]$Width,
        [int]$WindowWidth,
        [switch]$ClearBelow,
        [int]$CursorRow,
        [int]$CursorColumn
    )

    $esc = [char]27
    $fillChar = $script:MenuOptions.MenuFillChar
    $fillColor = $script:ColorCodes["$($script:MenuOptions.MenuFillColor)"]

    # Clear from the end of each row to the edge of the window, in case something wider
    # was there before. Not when the menu is as wide as the window though. The cursor stays
    # on the last column then, and clearing from there rubs out the border
    $clearRow = if ($Width -lt $WindowWidth) { "$esc[K" } else { "" }

    $rows = New-Object System.Collections.ArrayList
    foreach ($line in $Lines)
    {
        $rows.Add($fillColor + $fillChar + $script:ColorCodes["$($line.Color)"] + $line.Text + $fillColor + $fillChar + $clearRow) | Out-Null
    }

    # The 2 rows under the frame. They stay one short of the full width so they can always be cleared
    $rows.Add($script:ColorCodes["Yellow"] + (Get-TruncatedText -Text $Hint -Length ($Width - 1)) + "$esc[0m$esc[K") | Out-Null
    $rows.Add((Get-TruncatedText -Text $Status -Length ($Width - 1)) + "$esc[K") | Out-Null

    # hide the cursor, go to the top left of the window and draw over whatever is there
    $screen = "$esc[?25l$esc[H" + ($rows -join "`r`n")
    if ($ClearBelow) { $screen += "$esc[J" }

    if ($CursorRow -gt 0 -and $CursorColumn -gt 0)
    {
        return $screen + "$esc[$CursorRow;${CursorColumn}H$esc[?25h"
    }

    # leave the cursor on the row under the menu, prompts and anything an action prints go there
    $screen + "$esc[$($rows.Count + 1);1H"
}
