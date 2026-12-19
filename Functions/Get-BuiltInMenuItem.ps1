function Get-BuiltInMenuItem {
    <#
    .SYNOPSIS
        Creates a menu item from the definition of a built-in menu item.

    .DESCRIPTION
        Returns a new menu item, it is not added to a menu. Pipe it to Add-MenuItem
        or use Add-BuiltInMenuItem to do both in one go.

    .PARAMETER Item
        The key of the built-in item to retrieve.
        Valid values: GoToParent, GoToMainMenu, Exit, Timestamp, PSVersion

    .EXAMPLE
        Get-BuiltInMenuItem -Item 'GoToParent'

    .EXAMPLE
        Get-BuiltInMenuItem -Item 'Exit' | Add-MenuItem -Menu Main
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GoToParent', 'GoToMainMenu', 'Exit', 'Timestamp', 'PSVersion')]
        [string] $Item
    )

    if (-not $script:BuiltInItems.ContainsKey($Item)) {
        Write-Error "Unknown built-in item: '$Item'"
        return
    }

    $itemDef = $script:BuiltInItems[$Item]

    New-MenuItem `
        -Name           $itemDef.Name `
        -DisplayName    $itemDef.DisplayName `
        -Action         $itemDef.Action `
        -DisableConfirm:$itemDef.DisableConfirm
}
