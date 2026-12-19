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
    $menuLines = New-Object System.Collections.ArrayList
    $menuFrame = Get-MenuLine -Text ($options.MenuFillChar * [Math]::Max(0, $Width - 2)) -Color $options.MenuFillColor -Width $Width
    $menuEmpty = Get-MenuLine -Text "" -Color $options.MenuFillColor -Width $Width
    $itemCount = $Menu.MenuItems.Count

    # Without items or footer text the frame is 9 rows: border, menu name, heading, sub heading,
    # border, an empty row above and below the items, and the 2 borders round the footer.
    # The footer can have half of what is left at most, the rest is for the items
    $footerLines = @(Get-FooterLines -Width ($Width - 4) -MaxLines ([Math]::Max(1, [Math]::Floor(($Height - 9) / 2))))
    $itemRows = $Height - 9 - $footerLines.Count

    # In a small window there is not enough room for all of that, so leave bits out until
    # there are 3 rows for items. The least useful bits go first
    $showSpacers = $true
    $showFooter = $true
    $showHeading = $true
    if ($itemRows -lt 3) { $showSpacers = $false; $itemRows += 2 }
    if ($itemRows -lt 3) { $showFooter = $false; $itemRows += $footerLines.Count + 1 }
    if ($itemRows -lt 3) { $showHeading = $false; $itemRows += 2 }
    $itemRows = [Math]::Max(1, $itemRows)

    # Header block
    $menuName = if ($Menu.DisplayName) { $Menu.DisplayName } else { $Menu.Name }
    $menuLines.Add($menuFrame) | Out-Null
    $menuLines.Add((Get-MenuLine -Text $menuName -Color $options.MenuNameColor -Width $Width)) | Out-Null
    if ($showHeading)
    {
        $menuLines.Add((Get-MenuLine -Text $options.Heading -Color $options.HeadingColor -Width $Width)) | Out-Null
        $menuLines.Add((Get-MenuLine -Text $options.SubHeading -Color $options.SubHeadingColor -Width $Width)) | Out-Null
    }
    $menuLines.Add($menuFrame) | Out-Null
    if ($showSpacers) { $menuLines.Add($menuEmpty) | Out-Null }

    # Body item lines
    # If there are items below the ones that fit, the last row says how many
    $ScrollOffset = Get-ScrollOffset -SelectedIndex $SelectedIndex -ScrollOffset $ScrollOffset -ItemCount $itemCount -Rows $itemRows
    $moreBelow = ($itemRows -ge 2) -and ($ScrollOffset + $itemRows -lt $itemCount)
    $endIndex = if ($moreBelow) { $ScrollOffset + $itemRows - 2 } else { [Math]::Min($ScrollOffset + $itemRows, $itemCount) - 1 }
    # widest an item can be: the row without its first space and the ">> " and " <<" round the text
    $textWidth = $Width - 2 - 1 - 6
    $counter = 0

    if ($itemCount -eq 0)
    {
        $menuLines.Add((Get-MenuLine -Text "[No items in this menu]" -IsMenuItem $true -Color DarkYellow -Width $Width)) | Out-Null
        $counter++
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
            $menuLines.Add((Get-MenuLine -Text ">> $displayText <<" -IsMenuItem $true -Color DarkGreen -Width $Width)) | Out-Null
        }
        elseif ($Checked -contains $i)
        {
            $menuLines.Add((Get-MenuLine -Text "   $displayText   " -IsMenuItem $true -Color DarkGreen -Width $Width)) | Out-Null
        }
        else
        {
            $menuLines.Add((Get-MenuLine -Text "   $displayText   " -IsMenuItem $true -Color $options.MenuItemColor -Width $Width)) | Out-Null
        }
        $counter++
    }

    if ($moreBelow)
    {
        $truncated = $itemCount - $endIndex - 1
        $menuLines.Add((Get-MenuLine -Text "   [and $truncated more items]" -IsMenuItem $true -Color DarkGray -Width $Width)) | Out-Null
        $counter++
    }

    # fill up the rest so the footer is always in the same place
    while ($counter -lt $itemRows)
    {
        $menuLines.Add($menuEmpty) | Out-Null
        $counter++
    }
    if ($showSpacers) { $menuLines.Add($menuEmpty) | Out-Null }

    # Footer block
    $menuLines.Add($menuFrame) | Out-Null
    if ($showFooter)
    {
        foreach ($footerText in $footerLines)
        {
            $menuLines.Add((Get-MenuLine -Text $footerText -Color $options.FooterTextColor -Width $Width)) | Out-Null
        }
        $menuLines.Add($menuFrame) | Out-Null
    }

    [pscustomobject]@{
        Lines        = $menuLines
        ScrollOffset = $ScrollOffset
        ItemRows     = $itemRows
    }
}
