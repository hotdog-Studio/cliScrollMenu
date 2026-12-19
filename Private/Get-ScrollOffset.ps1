# Works out which item goes on the first row so the selected item is always on screen.
# While there are items below the last row, that row is used for "[and x more items]",
# so there is one row less for items until the end of the list is showing
function Get-ScrollOffset
{
    Param(
        [int]$SelectedIndex,
        [int]$ScrollOffset,
        [int]$ItemCount,
        [int]$Rows
    )

    if ($ItemCount -le $Rows) { return 0 }
    # only room for the selected item itself
    if ($Rows -lt 2) { return $SelectedIndex }

    if ($SelectedIndex -lt $ScrollOffset)
    {
        $ScrollOffset = $SelectedIndex
    }
    else
    {
        $lastVisible = if ($ScrollOffset + $Rows -ge $ItemCount) { $ItemCount - 1 } else { $ScrollOffset + $Rows - 2 }
        if ($SelectedIndex -gt $lastVisible) { $ScrollOffset = $SelectedIndex - $Rows + 2 }
    }

    # dont scroll past the end, the last screen is full of items
    [Math]::Max(0, [Math]::Min($ScrollOffset, $ItemCount - $Rows))
}
