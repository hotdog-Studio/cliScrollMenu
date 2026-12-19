# Works out how the rows of a frame get shared out. Without footer text a frame is 9 rows
# plus the rows in the middle: border, menu name, heading, sub heading, border, an empty
# row above and below the middle, and the 2 borders round the footer. The footer can have
# half of what is left at most, the rest is for the middle (the items of a menu)
function Get-FrameLayout
{
    Param(
        [int]$Width,
        [int]$Height
    )

    $footerLines = @(Get-FooterLines -Width ($Width - 4) -MaxLines ([Math]::Max(1, [Math]::Floor(($Height - 9) / 2))))
    $itemRows = $Height - 9 - $footerLines.Count

    # In a small window there is not enough room for all of that, so leave bits out until
    # there are 3 rows for the middle. The least useful bits go first
    $showSpacers = $true
    $showFooter = $true
    $showHeading = $true
    if ($itemRows -lt 3) { $showSpacers = $false; $itemRows += 2 }
    if ($itemRows -lt 3) { $showFooter = $false; $itemRows += $footerLines.Count + 1 }
    if ($itemRows -lt 3) { $showHeading = $false; $itemRows += 2 }

    [pscustomobject]@{
        ItemRows    = [Math]::Max(1, $itemRows)
        FooterLines = $footerLines
        ShowSpacers = $showSpacers
        ShowFooter  = $showFooter
        ShowHeading = $showHeading
    }
}
