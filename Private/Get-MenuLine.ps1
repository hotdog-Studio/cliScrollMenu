# Makes one row of the menu. The text always comes back exactly as wide as the space
# between the two borders, padded with spaces or cut short, so a long name cant break the frame
function Get-MenuLine
{
    Param(
        [string]$Text,
        [ConsoleColor]$Color = [System.ConsoleColor]::White,
        [int]$Width,
        [bool]$IsMenuItem = $false
    )

    $inner = [Math]::Max(0, $Width - 2)

    # items start one space in from the border
    $lineText = if ($IsMenuItem) { " $Text" } else { $Text }
    # this runs for every row of every frame, so only call out for the rows that are too long
    if ($lineText.Length -gt $inner) { $lineText = Get-TruncatedText -Text $lineText -Length $inner }

    if (-not $IsMenuItem)
    {
        # everything that is not an item goes in the middle
        $padding = [Math]::Floor(($inner - $lineText.Length) / 2)
        $lineText = ' ' * $padding + $lineText
    }

    [pscustomobject]@{ Text = $lineText.PadRight($inner); Color = $Color }
}
