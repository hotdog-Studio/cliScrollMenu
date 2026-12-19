function Add-BuiltInMenuItem {
    <#
    .SYNOPSIS
        Adds a pre-defined built-in menu item to a named cliMenu menu.

    .PARAMETER MenuName
        The Name of the menu to add the item to (e.g. 'Main').

    .PARAMETER Item
        The key of the built-in item to add.
        Valid values: GoToParent, GoToMainMenu, Exit, Timestamp, PSVersion

    .EXAMPLE
        Add-BuiltInMenuItem -MenuName 'Main' -Item 'GoToParent'

    .EXAMPLE
        # Add multiple items
        'GoToParent','GoToMainMenu','Exit','Timestamp','PSVersion' | ForEach-Object {
            Add-BuiltInMenuItem -MenuName 'Main' -Item $_
        }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $MenuName,

        [Parameter(Mandatory)]
        [ValidateSet('GoToParent', 'GoToMainMenu', 'Exit', 'Timestamp', 'PSVersion')]
        [string] $Item
    )

    if (-not $script:BuiltInItems.ContainsKey($Item)) {
        Write-Error "Unknown built-in item: '$Item'"
        return
    }

    Get-BuiltInMenuItem -Item $Item | Add-MenuItem -Menu $MenuName

    Write-Verbose "Added built-in item '$Item' to menu '$MenuName'"
}
