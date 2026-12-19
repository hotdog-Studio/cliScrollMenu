# Size to draw the menu at. That is the window, unless MaxWidth or MaxHeight is smaller.
# It is looked up for every frame so the menu follows the window when it gets resized
function Get-MenuSize
{
    $window = Get-WindowSize
    $maxWidth = $script:MenuOptions.MaxWidth
    $maxHeight = $script:MenuOptions.MaxHeight

    # 0 means no maximum
    $width = if ($maxWidth -gt 0 -and $maxWidth -lt $window.Width) { $maxWidth } else { $window.Width }
    $height = if ($maxHeight -gt 0 -and $maxHeight -lt $window.Height) { $maxHeight } else { $window.Height }

    # A console without escape codes goes to the next row by itself when the last column
    # is written, so every row would get an empty one after it. Stay one column short there
    if ($width -ge $window.Width -and -not (Test-VirtualTerminal)) { $width = $window.Width - 1 }

    [pscustomobject]@{ Width = $width; Height = $height; WindowWidth = $window.Width }
}
