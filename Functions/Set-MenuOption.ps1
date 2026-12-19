<#
.Synopsis
    Sets the options for the menu.
.DESCRIPTION
    This function allows you to set various options for the menu, such as the fill character, colors, and text.
.PARAMETER MenuFillChar
    The character to use for filling the menu.
.PARAMETER MenuFillColor
    The color to use for filling the menu.
.PARAMETER Heading
    The heading for the menu.
.PARAMETER HeadingColor
    The color for the heading.
.PARAMETER SubHeading
    The sub-heading for the menu.
.PARAMETER SubHeadingColor
    The color for the sub-heading.
.PARAMETER FooterText
    The text for the footer.
.PARAMETER FooterTextColor
    The color for the footer text.
.PARAMETER MenuItemColor
    The color for the menu items.
.PARAMETER MenuNameColor
    The color for the menu name.
.PARAMETER MaxWidth
    The maximum width of the menu. The menu is never wider than the window, use 0 to
    always make it as wide as the window.
.PARAMETER MaxHeight
    The maximum height of the menu. The menu is never higher than the window, use 0 to
    always make it as high as the window.
.EXAMPLE
    Set-MenuOption -MenuFillChar "#" -MenuFillColor Blue
.EXAMPLE
    Set-MenuOption -MaxWidth 0 -MaxHeight 0
.NOTES
    NAME: Set-MenuOption
    KEYWORDS: General scripting Controller Menu
#>
function Set-MenuOption
{
[cmdletbinding()]
Param
(
    [ValidateLength(1,1)]
    [string]
    $MenuFillChar
    ,
    [ConsoleColor]
    $MenuFillColor
    ,
    [string]
    $Heading
    ,
    [ConsoleColor]
    $HeadingColor
    ,
    [string]
    $SubHeading
    ,
    [ConsoleColor]
    $SubHeadingColor
    ,
    [string]
    $FooterText
    ,
    [ConsoleColor]
    $FooterTextColor
    ,
    [consolecolor]
    $MenuItemColor
    ,
    [consolecolor]
    $MenuNameColor
    ,
    [ValidateRange(0, 10000)]
    [int]
    $MaxWidth
    ,
    [ValidateRange(0, 10000)]
    [int]
    $MaxHeight
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"

    foreach ($key in $PSBoundParameters.Keys)
    {
        # -Verbose and the like are in PSBoundParameters as well, only take the menu options
        if ($script:MenuOptions.PSObject.Properties.Name -notcontains $key) { continue }

        Write-Verbose -Message "$f -  Setting [$key] to value $($PSBoundParameters.$key)"
        $script:MenuOptions.$key = $PSBoundParameters.$key
    }
}

END
{
    Write-Verbose -Message "$f - END"
}
}