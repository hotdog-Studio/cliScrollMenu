<#
.Synopsis
    Displays a menu and handles user selection.
.DESCRIPTION
    This function displays a menu with the specified name once and allows the user to select an option.
    The selected item is invoked and whatever its Action returns is returned.

    If escape is pressed nothing is invoked, and the same object as the built-in GoToParent item
    is returned ([PSCustomObject]@{ menu = "back" }).

    Use Show-SubMenu to keep a menu on screen until the user leaves it.
.PARAMETER InvokeItem
    The index of the menu item to invoke. The menu is not displayed.
.PARAMETER Force
    Forces the execution of the selected menu item without confirmation.
.PARAMETER MenuName
    The name of the menu to display. Defaults to the main menu.
.PARAMETER LastResult
    OPTIONAL. The result of the last executed menu item, it is shown under the menu.
.PARAMETER Multi
    OPTIONAL. If set, allows multiple selections in the menu. Space toggles an item and
    enter invokes all the selected items.
.EXAMPLE
    Show-Menu -MenuName Main
.EXAMPLE
    Show-Menu -MenuName Main -InvokeItem 0 -Force
.NOTES
    NAME: Show-Menu
    KEYWORDS: General scripting Controller Menu
#>
function Show-Menu
{
    [cmdletbinding()]
    Param
    (
        [int]$InvokeItem,
        [switch]$Force,
        [string]$MenuName,
        $LastResult,
        [switch]$Multi
    )

    if ($script:Menus.Count -eq 0)
    {
        Write-Warning -Message "Please add a menu first using the New-Menu cmdlet"
        return
    }

    if ($PSBoundParameters.ContainsKey('MenuName')) {
        $menu = Find-Menu -Name $MenuName
    } else {
        $menu = $script:Menus | Where-Object { $_.IsMainMenu } | Select-Object -First 1
    }
    if (-not $menu) { Write-Error -Message "Could not find menu [$MenuName]"; return }

    if ($PSBoundParameters.ContainsKey('InvokeItem'))
    {
        # no menu on screen for this one, just run the item
        if ($InvokeItem -lt 0 -or $InvokeItem -ge $menu.MenuItems.Count)
        {
            Write-Error -Message "Menu [$($menu.Name)] does not have an item $InvokeItem"
            return
        }
        $picked = @($InvokeItem)
    }
    else
    {
        $selection = Select-MenuItem -Menu $menu -LastResult $LastResult -Multi:$Multi -KeepOutput
        # escape is the same as picking the built in Go Back item
        if ($selection.Key -eq "Escape") { return [PSCustomObject]@{ menu = "back" } }
        $picked = $selection.Picked
    }

    foreach ($index in $picked)
    {
        try
        {
            Invoke-MenuItem -MenuItem $menu.MenuItems[$index] -Force:$Force
        }
        catch
        {
            # pass it on as an error from Show-Menu, that way a broken action stops this
            # call and not the whole script
            $PSCmdlet.ThrowTerminatingError($_)
        }
    }
}
