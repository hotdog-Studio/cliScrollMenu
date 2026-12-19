# Finds a menu by its exact name. Get-Menu -Name takes wildcards, which goes wrong for
# names like "C:\temp\[backup]", so everything inside the module uses this
function Find-Menu
{
    Param(
        [string]$Name
    )

    foreach ($menu in $script:Menus)
    {
        if ($menu.Name -eq $Name) { return $menu }
    }
}
