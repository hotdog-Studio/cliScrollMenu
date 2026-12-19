function Show-ListMenu
{
<#
.Synopsis
    Display a menu from a list and return what the user selected.

.DESCRIPTION
    Creates and displays a one-off menu from a list. The list can be objects with a
    DisplayName and a Value, in which case the Value of the selected item is returned.
    It can also be a list of anything else (strings, files...), then the selected
    object itself is returned.

    Nothing is returned when the user presses escape, or selects an item with a
    Value of $null.

.PARAMETER MenuItems
    The list to choose from. Each entry can have these properties:
        DisplayName          The text to show. Without it the object itself is shown.
        Value                What to return when the entry is selected. Without it the
                             object itself is returned.
        DisableMultiSelect   Set to $true for entries that can not be toggled with -Multi,
                             like a Cancel option.

.PARAMETER MenuName
    Optional title for this menu. Defaults to "ListMenu".

.PARAMETER Force
    Not used, the entries of a list menu never ask for confirmation. It is still here
    so scripts that pass it keep working.

.PARAMETER LastResult
    OPTIONAL. The result of the last executed menu item, it is shown under the menu.
.PARAMETER Multi
    OPTIONAL. If set, allows multiple selections in the menu. Space toggles an entry and
    enter returns all the selected ones. If only one was selected you get just that one
    back and not an array, wrap the call in @() if you always want an array.
.EXAMPLE
    $items = @(
        [pscustomobject]@{ DisplayName = "Option 1"; Value = 1 },
        [pscustomobject]@{ DisplayName = "Option 2"; Value = 2 },
        [pscustomobject]@{ DisplayName = "Option 3"; Value = 3 },
        [pscustomobject]@{ DisplayName = "Cancel"; Value = $null; DisableMultiSelect = $true }
    )
    $selected = Show-ListMenu -MenuItems $items
.EXAMPLE
    $colour = Show-ListMenu -MenuItems "Red", "Green", "Blue" -MenuName "Pick a colour"

.NOTES
    NAME: Show-ListMenu
    KEYWORDS: General scripting Controller Menu List
#>
    [CmdletBinding()]
    Param
    (
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [pscustomobject[]]
        $MenuItems
        ,
        [string]
        $MenuName = "ListMenu"
        ,
        [switch]
        $Force
        ,
        [switch]
        $Multi
        ,
        $LastResult
    )

    # Build a menu just for this list. It does not go in the list of menus, so there is
    # nothing to clean up afterwards and the name cant clash with a real menu
    $listItems = New-Object -TypeName System.Collections.ArrayList
    foreach ($entry in $MenuItems)
    {
        if ($entry -is [System.Collections.IDictionary]) {
            $hasValue = $entry.Contains("Value")
        } else {
            $hasValue = $null -ne $entry.PSObject.Properties["Value"]
        }

        $displayName = $entry.DisplayName
        if ($null -eq $displayName) { $displayName = "$entry" }

        $listItem = [pscustomobject]@{
            DisplayName        = $displayName
            DisableMultiSelect = $entry.DisableMultiSelect -eq $true
            Value              = if ($hasValue) { $entry.Value } else { $entry }
        }
        $listItems.Add($listItem) | Out-Null
    }

    $listMenu = [pscustomobject]@{
        Name        = $MenuName
        DisplayName = $MenuName
        IsMainMenu  = $false
        MenuItems   = $listItems
    }

    $selection = Select-MenuItem -Menu $listMenu -LastResult $LastResult -Multi:$Multi

    foreach ($index in $selection.Picked)
    {
        $value = $listItems[$index].Value
        # the comma is there so a Value that is an array comes back as one thing
        if ($null -ne $value) { ,$value }
    }
}
