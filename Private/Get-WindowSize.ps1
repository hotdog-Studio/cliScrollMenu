# Size of the console window in characters
function Get-WindowSize
{
    $window = $Host.UI.RawUI.WindowSize
    $width = $window.Width
    $height = $window.Height

    # no console to ask (output redirected etc), go with the old defaults
    if ($width -le 0) { $width = 80 }
    if ($height -le 0) { $height = 25 }

    [pscustomobject]@{ Width = $width; Height = $height }
}
