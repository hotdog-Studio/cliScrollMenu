# Puts a frame together: the header with the title in it, the rows for the middle and the
# footer. Body is rows made with Get-MenuLine. Empty rows get added until the middle is
# full, so the footer is always in the same place
function Join-MenuFrame
{
    Param(
        [PSCustomObject]$Layout,
        [string]$Title,
        [object[]]$Body,
        [int]$Width
    )

    $options = $script:MenuOptions
    $menuLines = New-Object System.Collections.ArrayList
    $menuFrame = Get-MenuLine -Text ($options.MenuFillChar * [Math]::Max(0, $Width - 2)) -Color $options.MenuFillColor -Width $Width
    $menuEmpty = Get-MenuLine -Text "" -Color $options.MenuFillColor -Width $Width

    # Header block
    $menuLines.Add($menuFrame) | Out-Null
    $menuLines.Add((Get-MenuLine -Text $Title -Color $options.MenuNameColor -Width $Width)) | Out-Null
    if ($Layout.ShowHeading)
    {
        $menuLines.Add((Get-MenuLine -Text $options.Heading -Color $options.HeadingColor -Width $Width)) | Out-Null
        $menuLines.Add((Get-MenuLine -Text $options.SubHeading -Color $options.SubHeadingColor -Width $Width)) | Out-Null
    }
    $menuLines.Add($menuFrame) | Out-Null
    if ($Layout.ShowSpacers) { $menuLines.Add($menuEmpty) | Out-Null }

    # Body
    $counter = 0
    foreach ($row in $Body)
    {
        $menuLines.Add($row) | Out-Null
        $counter++
    }
    while ($counter -lt $Layout.ItemRows)
    {
        $menuLines.Add($menuEmpty) | Out-Null
        $counter++
    }
    if ($Layout.ShowSpacers) { $menuLines.Add($menuEmpty) | Out-Null }

    # Footer block
    $menuLines.Add($menuFrame) | Out-Null
    if ($Layout.ShowFooter)
    {
        foreach ($footerText in $Layout.FooterLines)
        {
            $menuLines.Add((Get-MenuLine -Text $footerText -Color $options.FooterTextColor -Width $Width)) | Out-Null
        }
        $menuLines.Add($menuFrame) | Out-Null
    }

    # the comma is there so the caller gets the list and not the rows one by one
    ,$menuLines
}
