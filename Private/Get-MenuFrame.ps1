# Builds every row of the menu frame as text: the header, the items that fit and the footer.
# Nothing gets written to the console in here, which is what makes it possible to test.
# Height is the number of rows the frame can use. The rows come back in Lines, together
# with the scroll offset that was used and how many rows there are for items
function Get-MenuFrame
{
    Param(
        [PSCustomObject]$Menu,
        [int]$SelectedIndex = 0,
        [int]$ScrollOffset = 0,
        [int[]]$Checked = @(),
        [switch]$Multi,
        [int]$Width,
        [int]$Height
    )

    $options = $script:MenuOptions
    $layout = Get-FrameLayout -Width $Width -Height $Height
    $itemRows = $layout.ItemRows
    $itemCount = $Menu.MenuItems.Count
    $itemLines = New-Object System.Collections.ArrayList

    # If there are items below the ones that fit, the last row says how many
    $ScrollOffset = Get-ScrollOffset -SelectedIndex $SelectedIndex -ScrollOffset $ScrollOffset -ItemCount $itemCount -Rows $itemRows
    $moreBelow = ($itemRows -ge 2) -and ($ScrollOffset + $itemRows -lt $itemCount)
    $endIndex = if ($moreBelow) { $ScrollOffset + $itemRows - 2 } else { [Math]::Min($ScrollOffset + $itemRows, $itemCount) - 1 }
    # widest an item can be: the row without its first space and the ">> " and " <<" round the text
    $textWidth = $Width - 2 - 1 - 6

    if ($itemCount -eq 0)
    {
        $itemLines.Add((Get-MenuLine -Text "[No items in this menu]" -IsMenuItem $true -Color DarkYellow -Width $Width)) | Out-Null
    }

    for ($i = $ScrollOffset; $i -le $endIndex; $i++)
    {
        $item = $Menu.MenuItems[$i]
        $itemName = if ($item.DisplayName) { $item.DisplayName } else { $item.Name }
        $displayText = "$($i + 1). $itemName"

        if ($Multi)
        {
            # a box to show if its ticked, items that cant be ticked dont get one
            $box = if ($item.DisableMultiSelect) { "   " } elseif ($Checked -contains $i) { "[x]" } else { "[ ]" }
            $displayText = "$box $displayText"
        }
        if ($displayText.Length -gt $textWidth) { $displayText = Get-TruncatedText -Text $displayText -Length $textWidth }

        if ($i -eq $SelectedIndex)
        {
            $itemLines.Add((Get-MenuLine -Text ">> $displayText <<" -IsMenuItem $true -Color DarkGreen -Width $Width)) | Out-Null
        }
        elseif ($Checked -contains $i)
        {
            $itemLines.Add((Get-MenuLine -Text "   $displayText   " -IsMenuItem $true -Color DarkGreen -Width $Width)) | Out-Null
        }
        else
        {
            $itemLines.Add((Get-MenuLine -Text "   $displayText   " -IsMenuItem $true -Color $options.MenuItemColor -Width $Width)) | Out-Null
        }
    }

    if ($moreBelow)
    {
        $truncated = $itemCount - $endIndex - 1
        $itemLines.Add((Get-MenuLine -Text "   [and $truncated more items]" -IsMenuItem $true -Color DarkGray -Width $Width)) | Out-Null
    }

    $menuName = if ($Menu.DisplayName) { $Menu.DisplayName } else { $Menu.Name }

    [pscustomobject]@{
        Lines        = Join-MenuFrame -Layout $layout -Title $menuName -Body $itemLines -Width $Width
        ScrollOffset = $ScrollOffset
        ItemRows     = $itemRows
    }
}
