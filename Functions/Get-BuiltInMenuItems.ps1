function Get-BuiltInMenuItems {
    <#
    .SYNOPSIS
        Lists the available built-in menu item keys.
    #>
    $script:BuiltInItems.Keys | Sort-Object | ForEach-Object {
        [PSCustomObject]@{
            Key         = $_
            DisplayName = $script:BuiltInItems[$_].DisplayName
        }
    }
}