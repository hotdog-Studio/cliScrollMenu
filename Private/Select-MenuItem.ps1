# Draws a menu and lets the user move round it until they press enter or escape.
# Nothing gets run in here. It only says what was picked, so Show-Menu, Show-SubMenu and
# Show-ListMenu can all use it and each do their own thing with the answer
function Select-MenuItem
{
    Param(
        [PSCustomObject]$Menu,
        [int]$SelectedIndex = 0,
        [int]$ScrollOffset = 0,
        $LastResult,
        [switch]$Multi,
        [switch]$KeepOutput
    )

    $esc = [char]27
    $maxItems = $Menu.MenuItems.Count
    $SelectedIndex = [Math]::Max(0, [Math]::Min($SelectedIndex, $maxItems - 1))
    # the items ticked with space. Its only for this one showing of the menu, so nothing
    # is left behind for the next menu
    $checked = New-Object System.Collections.ArrayList
    $status = Format-MenuResult -Result $LastResult
    $inputLine = if ($Multi) { "Use UP/DOWN arrows to navigate, SPACE to toggle, ENTER to select, ESC to go back" } else { "Use UP/DOWN arrows to navigate, ENTER to select, ESC to go back" }

    # With KeepOutput the first frame leaves the rows under the menu alone, so anything the
    # last action printed there can still be read. They get cleared once a key is pressed
    $clearBelow = -not $KeepOutput

    try
    {
        while ($true)
        {
            # 4 rows are not part of the frame: the hint, the status, the row that prompts
            # get typed on and a spare one under that
            $size = Get-MenuSize
            $frame = Get-MenuFrame -Menu $Menu -SelectedIndex $SelectedIndex -ScrollOffset $ScrollOffset -Checked $checked -Multi:$Multi -Width $size.Width -Height ($size.Height - 4)
            $ScrollOffset = $frame.ScrollOffset

            $screen = ConvertTo-MenuScreen -Lines $frame.Lines -Hint $inputLine -Status $status -Width $size.Width -WindowWidth $size.WindowWidth -ClearBelow:$clearBelow
            Write-MenuScreen -Text $screen
            $clearBelow = $true

            $key = Read-MenuKey
            $halfPage = [Math]::Max(1, [Math]::Floor($frame.ItemRows / 2))

            if ($key -eq "Escape") { break }
            # nothing to move to or pick in an empty menu
            if ($maxItems -eq 0) { continue }
            if ($key -eq "Enter") { break }

            # Handle up arrow, goes round to the last item from the first
            if ($key -eq "UpArrow")
            {
                $SelectedIndex = if ($SelectedIndex -eq 0) { $maxItems - 1 } else { $SelectedIndex - 1 }
            }
            # Handle down arrow, goes round to the first item from the last
            elseif ($key -eq "DownArrow")
            {
                $SelectedIndex = if ($SelectedIndex -eq $maxItems - 1) { 0 } else { $SelectedIndex + 1 }
            }
            # Handle left arrow - move up by half the item rows
            elseif ($key -eq "LeftArrow")
            {
                $SelectedIndex = [Math]::Max($SelectedIndex - $halfPage, 0)
            }
            # Handle right arrow - move down by half the item rows
            elseif ($key -eq "RightArrow")
            {
                $SelectedIndex = [Math]::Min($SelectedIndex + $halfPage, $maxItems - 1)
            }
            elseif ($key -eq "PageUp")
            {
                $SelectedIndex = [Math]::Max($SelectedIndex - $frame.ItemRows, 0)
            }
            elseif ($key -eq "PageDown")
            {
                $SelectedIndex = [Math]::Min($SelectedIndex + $frame.ItemRows, $maxItems - 1)
            }
            elseif ($key -eq "Home")
            {
                $SelectedIndex = 0
            }
            elseif ($key -eq "End")
            {
                $SelectedIndex = $maxItems - 1
            }
            # Handle space - tick or untick the item, only in multi select and not for
            # items with DisableMultiSelect
            elseif ($key -eq "Spacebar" -and $Multi -and -not $Menu.MenuItems[$SelectedIndex].DisableMultiSelect)
            {
                if ($checked.Contains($SelectedIndex)) {
                    $checked.Remove($SelectedIndex)
                } else {
                    $checked.Add($SelectedIndex) | Out-Null
                }
            }
        }
    }
    finally
    {
        # always give the cursor back, also when the menu gets stopped with ctrl+c
        Write-MenuScreen -Text "$esc[?25h"
    }

    $picked = @()
    if ($key -eq "Enter")
    {
        # Enter takes everything that is ticked. If nothing is, or the cursor is on an item
        # that cant be ticked (Cancel, Go Back...), its only the item the cursor is on
        if ($checked.Count -gt 0 -and -not $Menu.MenuItems[$SelectedIndex].DisableMultiSelect) {
            $picked = @($checked | Sort-Object)
        } else {
            $picked = @($SelectedIndex)
        }
    }

    [pscustomobject]@{
        Key           = $key
        Picked        = $picked
        SelectedIndex = $SelectedIndex
        ScrollOffset  = $ScrollOffset
    }
}
