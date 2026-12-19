# The frame for the output of a command. It is a menu frame with the lines the command
# printed where the items would be. Top is the first line to show, it comes back changed
# when that would leave empty rows under the last line
function Get-OutputFrame
{
    Param(
        [string]$Title,
        [object[]]$Lines,
        [int]$Top = 0,
        [string]$EmptyText,
        [int]$Width,
        [int]$Height
    )

    $options = $script:MenuOptions
    $layout = Get-FrameLayout -Width $Width -Height $Height
    $outputLines = New-Object System.Collections.ArrayList
    $lineCount = @($Lines).Count
    # a space between the text and the border on both sides
    $textWidth = $Width - 4

    if ($lineCount -eq 0)
    {
        $outputLines.Add((Get-MenuLine -Text $EmptyText -IsMenuItem $true -Color DarkYellow -Width $Width)) | Out-Null
    }

    $Top = [Math]::Max(0, [Math]::Min($Top, $lineCount - $layout.ItemRows))
    $endIndex = [Math]::Min($Top + $layout.ItemRows, $lineCount) - 1

    for ($i = $Top; $i -le $endIndex; $i++)
    {
        $text = "$($Lines[$i])"
        if ($text.Length -gt $textWidth) { $text = Get-TruncatedText -Text $text -Length $textWidth }
        $outputLines.Add((Get-MenuLine -Text $text -IsMenuItem $true -Color $options.MenuItemColor -Width $Width)) | Out-Null
    }

    [pscustomobject]@{
        Lines    = Join-MenuFrame -Layout $layout -Title $Title -Body $outputLines -Width $Width
        Top      = $Top
        ItemRows = $layout.ItemRows
    }
}
