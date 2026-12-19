# Runs the action of a menu item and returns whatever it returns. Asks first, unless the
# item was made with -DisableConfirm or -Force is used. Every way of running an item
# (Show-Menu, -InvokeItem, multi select, Show-SubMenu) comes through here so they all
# follow the same rules
function Invoke-MenuItem
{
    Param(
        [PSCustomObject]$MenuItem,
        [switch]$Force
    )

    if ($MenuItem.ConfirmBeforeInvoke -and -not $Force)
    {
        $Continue = Read-Host -Prompt "Are you sure you want to execute [$($MenuItem.Name)] Y/N?"
        if ($Continue -ne 'y') { Write-Host "Execution aborted" -ForegroundColor DarkYellow; return }
    }

    if ($MenuItem.Action)
    {
        Write-Verbose "Invoking [$($MenuItem.Name)]"
        # an action with a param block gets the menu item it belongs to
        if ($MenuItem.Action.Ast.ParamBlock.Parameters.Count -gt 0) {
            & $MenuItem.Action $MenuItem
        } else {
            & $MenuItem.Action
        }
        Write-Verbose "Invoke DONE!"
    }
}
