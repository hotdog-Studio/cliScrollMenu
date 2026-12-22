# The frame for a command that runs in a terminal. It is a menu frame with the screen of
# the command where the items would be. Top is the line of the screen that goes on the
# first row, counted from the oldest line of its history.
#
# The screen has to be 4 columns narrower than the frame (a border and a space on both
# sides) and ItemRows high. BodyRow is the row of the frame its first row is on, which
# is needed to put the cursor in it
function Get-TerminalFrame
{
    Param(
        [string]$Title,
        [object]$Screen,
        [int]$Top = 0,
        [string]$EmptyText,
        [int]$Width,
        [int]$Height
    )

    $options = $script:MenuOptions
    $layout = Get-FrameLayout -Width $Width -Height $Height
    $rows = New-Object System.Collections.ArrayList

    if ($EmptyText)
    {
        $rows.Add((Get-MenuLine -Text $EmptyText -IsMenuItem $true -Color DarkYellow -Width $Width)) | Out-Null
    }
    else
    {
        # text the command gave no colour is drawn like a menu item
        $itemColor = $script:ColorCodes["$($options.MenuItemColor)"]
        for ($i = 0; $i -lt $layout.ItemRows; $i++)
        {
            # a row of the screen has its colours in it and switches them off at its end
            $text = " " + $Screen.GetLineAnsi($Top + $i, $itemColor) + " "
            $rows.Add([pscustomobject]@{ Text = $text; Color = $options.MenuItemColor }) | Out-Null
        }
    }

    # above the middle are a border, the title and a border. The heading is 2 more rows
    # and there can be an empty one
    $bodyRow = 3
    if ($layout.ShowHeading) { $bodyRow += 2 }
    if ($layout.ShowSpacers) { $bodyRow += 1 }

    [pscustomobject]@{
        Lines    = Join-MenuFrame -Layout $layout -Title $Title -Body $rows -Width $Width
        ItemRows = $layout.ItemRows
        BodyRow  = $bodyRow
    }
}
