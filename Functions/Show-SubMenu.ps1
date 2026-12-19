function Show-SubMenu
{
<#
.Synopsis
    Show a menu and keep it running until the user leaves it.
.DESCRIPTION
    Shows the menu again after each action, with the result of the action under the menu
    and the cursor still on the item that was invoked. This is the normal way to show any
    menu, main or sub.

    The loop ends when the user picks one of the built-in navigation items
    (see Add-BuiltInMenuItem) or presses escape:
        GoToParent or escape    returns to the caller, normally the Action of the parent menu
        GoToMainMenu            closes every sub-menu until the main menu is back on screen
        Exit                    closes all the menus and returns to the script that showed the first one

    To open a sub-menu, call Show-SubMenu from the Action of an item in the parent menu.
    Show-SubMenu does not return anything.

.PARAMETER MenuName
    The Name of the menu to display (as set with New-Menu -Name).

.PARAMETER Force
    Suppress the confirmation prompts of the menu items.

.EXAMPLE
    # Entry point, show the main menu
    Show-SubMenu -MenuName Main

.EXAMPLE
    # Parent menu item that opens the sub-menu and waits for it to finish
    $openSub = New-MenuItem -Name "OpenSub" -DisplayName "Open Sub-Menu" -DisableConfirm -Action {
        Show-SubMenu -MenuName "MySubMenu"
    }

    # "Back" item for the sub-menu
    Add-BuiltInMenuItem -MenuName "MySubMenu" -Item GoToParent

.NOTES
    NAME: Show-SubMenu
    KEYWORDS: General scripting Controller Menu
#>
    [CmdletBinding()]
    Param
    (
        [Parameter(Mandatory)]
        [string]
        $MenuName
        ,
        [switch]
        $Force
    )

    $menuObj = Find-Menu -Name $MenuName
    if (-not $menuObj) { Write-Error -Message "Menu [$MenuName] not found"; return }

    $lastResult = $null
    $selectedIndex = 0
    $scrollOffset = 0
    $firstTime = $true

    $script:MenuDepth++
    try
    {
        while ($true)
        {
            $selection = Select-MenuItem -Menu $menuObj -SelectedIndex $selectedIndex -ScrollOffset $scrollOffset -LastResult $lastResult -KeepOutput:(-not $firstTime)
            $firstTime = $false
            # remember where the cursor was, or it jumps back to the first item after every action
            $selectedIndex = $selection.SelectedIndex
            $scrollOffset = $selection.ScrollOffset

            if ($selection.Key -eq "Escape") { break }

            try
            {
                $lastResult = Invoke-MenuItem -MenuItem $menuObj.MenuItems[$selectedIndex] -Force:$Force
            }
            catch
            {
                # a broken action should not take the menu down with it, show what went wrong instead
                $lastResult = $_
            }

            # A menu that was opened by the action can ask to go further back than itself
            # (main or exit), that is left in $script:MenuNavigation for the menus above it
            $navigation = if ($script:MenuNavigation) { $script:MenuNavigation } else { Get-MenuNavigation -Result $lastResult }

            if ($navigation -eq "back") { break }
            if ($navigation -eq "exit")
            {
                $script:MenuNavigation = "exit"
                break
            }
            if ($navigation -eq "main")
            {
                if (-not $menuObj.IsMainMenu)
                {
                    $script:MenuNavigation = "main"
                    break
                }
                # this is the main menu, so this is as far back as it goes
                $script:MenuNavigation = $null
            }
        }
    }
    finally
    {
        $script:MenuDepth--
        if ($script:MenuDepth -le 0)
        {
            # that was the last menu, nothing left to go back to
            $script:MenuDepth = 0
            $script:MenuNavigation = $null
        }
    }
}
