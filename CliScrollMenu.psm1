# ---------------------------------------------------------------------------
# Internal registry of built-in items
# ---------------------------------------------------------------------------
$script:BuiltInItems = @{
    # Go to parent menu
    'GoToParent' = @{
        Name           = 'BuiltIn_GoToParent'
        DisplayName    = 'Go Back'
        Action         = {  [PSCustomObject]@{ menu = "back" } }
        DisableConfirm = $true
    }
    
    # Go to top level menu
    'GoToMainMenu' = @{
        Name           = 'BuiltIn_GoToMainMenu'
        DisplayName    = 'Go to Main Menu'
        Action         = {  [PSCustomObject]@{ menu = "main" } }
        DisableConfirm = $true
    }

    # Exits all menus
    'Exit' = @{
        Name           = 'BuiltIn_Exit'
        DisplayName    = 'Exit'
        Action         = {  [PSCustomObject]@{ menu = "exit" } }
        DisableConfirm = $true
    }
 
    # Prints the current date and time
    'Timestamp' = @{
        Name           = 'BuiltIn_Timestamp'
        DisplayName    = 'Show current date/time'
        Action         = {  Write-Output "Current time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" }
        DisableConfirm = $true
    }
 
    # Prints the current PowerShell version
    'PSVersion' = @{
        Name           = 'BuiltIn_PSVersion'
        DisplayName    = 'Show PowerShell version'
        Action         = {  Write-Output "PowerShell version: $($PSVersionTable.PSVersion)" }
        DisableConfirm = $true
    }
}
 
# ---------------------------------------------------------------------------
# Public helper function
# ---------------------------------------------------------------------------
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
 
    $itemDef = $script:BuiltInItems[$Item]
 
    $menuItem = New-MenuItem `
        -Name           $itemDef.Name `
        -DisplayName    $itemDef.DisplayName `
        -Action         $itemDef.Action `
        -DisableConfirm:$itemDef.DisableConfirm
 
    $menuItem | Add-MenuItem -Menu $MenuName
 
    Write-Verbose "Added built-in item '$Item' to menu '$MenuName'"
}

function Add-MenuItem
{
<#
.Synopsis
   Add a Menu Item to a menu. 
.DESCRIPTION
   Add a Menu Item to a menu. This cmdlet support input (Menu Items) from the pipeline. 
.EXAMPLE
   C:> $items = Get-MenuItem -MenuName main
   C:> $items | Add-MenuItem -Menu subMenu
   
   This will copy Menu Items from the main Menu and add them to the Menu subMenu.
.EXAMPLE
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Show-Command -Name Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> $item = New-MenuItem @newMenuItem
   C:> $item | Add-MenuItem -Menu main
   
   This will create a new Menu Item and add it to the main Menu using the pipeline.
.EXAMPLE
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Show-Command -Name Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> $item = New-MenuItem @newMenuItem
   C:> Add-MenuItem -Menu main -MenuItem $item
   
   This will create a new Menu Item and add it to the main Menu.
.NOTES
   NAME: Add-MenuItem
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding()]
Param 
(
    [Parameter(Mandatory)]
    [string]
    $Menu
    ,
    [Parameter(Mandatory, ValueFromPipeline)]
    [PSCustomObject]
    $MenuItem
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{
    Write-Verbose "getting menu"
    $menuObject = Get-Menu -Name "$Menu"
    
    if ($menuObject)
    {
        write-verbose "found menu"
        foreach ($Item in $menuObject.MenuItems)
        {
            if ($Item.Name -eq $MenuItem.Name)
            {
                Write-Error -Message "$f -  Duplicate MenuItem name detected in menu [$($menuObject.Name)]"
                break
            }
        }

        $menuIndex = $script:Menus.IndexOf($menuObject)
        write-verbose "menuindex [$menuIndex]"
        if ($menuIndex -ge 0)
        {
            $null = $script:Menus[$menuIndex].MenuItems.Add($MenuItem)
        }
    }
    else {
        Write-Verbose "no menuobject"
    } 
}

END
{
    Write-Verbose -Message "$f - END"
}
}

function Get-BuiltInMenuItem {
    <#
    .SYNOPSIS
        Retrieves the definition of a built-in menu item by key.
 
    .PARAMETER Item
        The key of the built-in item to retrieve.
        Valid values: GoToParent, GoToMainMenu, Exit, Timestamp, PSVersion

    .EXAMPLE
        Get-BuiltInMenuItem -Item 'GoToParent'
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
 
    return Get-MenuItem -Name $script:BuiltInItems[$Item].Name
}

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

$script:Menus = New-Object -TypeName System.Collections.ArrayList

$script:MenuOptions = [pscustomobject]@{
    MenuFillChar    = "*"
    MenuFillColor   = [consolecolor]::White
    Heading         = "" 
    HeadingColor    = [consolecolor]::White
    SubHeading      = ""
    SubHeadingColor = [consolecolor]::White
    FooterText      = ""
    FooterTextColor = [consolecolor]::White
    MenuItemColor   = [consolecolor]::White
    MenuNameColor   = [consolecolor]::White
    MaxWidth        = 80
    MaxHeight       = 80
}

function Get-Menu
{
<#
.Synopsis
   Get a list of menus
.DESCRIPTION
   Returns a list of menus by name, id or just the main menu
.EXAMPLE
   C:> Get-Menu
   
   Returns all menus
.EXAMPLE
   C:> Get-Menu -MainMenu
   
   Returns the Main Menu only
.EXAMPLE
   C:> Get-Menu -MenuID 1
   
   Returns the menu of the specified index
.EXAMPLE
   C:> Get-Menu -Name main*
   
   Returns all the menus which has a name that starts with main
.NOTES
   NAME: Get-Menu
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding(DefaultParameterSetName='none')]
[OutputType([PSCustomObject])]
Param
(
    [Parameter(ParameterSetName="MainMenu")]
    [switch]
    $MainMenu
    ,
    [Parameter(ParameterSetName='ByID')]
    [int]
    $MenuID
    ,
    [Parameter(ParameterSetName="ByName")]
    [string]
    $Name
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{
    if ($PSBoundParameters.ContainsKey("MainMenu"))
    {
        $script:Menus.Where({$_.IsMainMenu -eq $true})
    }
    
    if ($PSBoundParameters.ContainsKey("MenuID"))
    {
        $script:Menus[$MenuID]
    }

    if ($PSBoundParameters.ContainsKey("Name"))
    {
        $script:Menus.Where({$_.Name -like "$Name"})
    }
    
    if($PSCmdLet.ParameterSetName -eq "none")
    {
        $script:Menus
    }
}

END
{
    Write-Verbose -Message "$f - END"
}
}

function Get-MenuItem
{
<#
.Synopsis
   Get a list of menu-items
.DESCRIPTION
   Returns a list of menus by Menu-name, Menu-ID or the menu object
.EXAMPLE
   C:> Get-MenuItem
   
   Returns all menu-items for all menus
.EXAMPLE
   C:> Get-MenuItem -MenuName MainMenu
   
   Returns the menu-items for the menu with name MainMenu
.EXAMPLE
   C:> Get-MenuItem -MenuId 1
   
   Returns the menu-items for the menu with id 1
.EXAMPLE
   C:> $Menu = Get-Menu -Name SubMenuSkype
   C:> Get-MenuItem -MenuObject $Menu
   
   Returns all the menu-items for the menu with name SubMenuSkype
.EXAMPLE   
   C:> Get-Menu -Name SubMenuSkype | Get-MenuItem
   
   Returns all the menu-items for the menu with name SubMenuSkype
.NOTES
   NAME: Get-MenuItem
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding(DefaultParameterSetName='none')]
[OutputType([PSCustomObject])]
Param
(
    [Parameter(ParameterSetName="ByName")]
    [string[]]
    $MenuName
    ,
    [Parameter(ParameterSetName="ById")]
    [int]
    $MenuId
    ,
    [Parameter(ValueFromPipeline, ParameterSetName="ByObject")]
    [PSCustomObject]
    $MenuObject
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{    
    if ($PSCmdlet.ParameterSetName -eq "none")
    {        
        $script:Menus.MenuItems 
    }

    if ($PSBoundParameters.ContainsKey("MenuName"))
    {
        write-verbose -message "$f -  Getting by MenuName"
        $script:Menus.Where({$_.Name -eq "$MenuName"}) | Select-Object -ExpandProperty MenuItems
    }

    if ($PSBoundParameters.Containskey("MenuId"))
    {
        $script:Menus[$MenuId].MenuItems
    }

    if ($PSCmdlet.ParameterSetName -eq "ByObject")
    {
        $MenuObject.MenuItems
    }
}

END
{
    Write-Verbose -Message "$f - END"
}
}

function Get-MenuOption
{
<#
.Synopsis
   Get a list menu options
.DESCRIPTION
   Returns a PSCustomObject with all menu options. This CmdLet has no parameters
.EXAMPLE
   C:> Get-MenuOption
   
   Returns all menu-items for all menus
.NOTES
   NAME: Get-MenuItem
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding()]
[OutputType([PSCustomObject])]
Param
()
    $script:MenuOptions
}

function New-Menu
{
<#
.Synopsis
   Create a new Menu
.DESCRIPTION
   You can create as many menus you like, however you may only have one main Menu. The Menu must
   have a name, hence the Name parameter is Mandatory. The first Menu you create will become
   the main Menu even if you do not specify the IsMainMenu switch.
.PARAMETER Name
   Normally you would like to specify a name without space and Camel-case the name.
.EXAMPLE
   C:> New-Menu -Name "MainMenu"
   
   This will create a new Menu with name MainMenu. If this is the first Menu, it will be
   created as a main Menu
.EXAMPLE
   C:> New-Menu -Name "MainMenu" -IsMainMenu
   
   This will create a new Menu with name MainMenu and set is as a main Menu
.EXAMPLE
   C:> New-Menu -Name "sub1" -DisplayName "Sub-Menu for Skype"
   
   This will create a new Menu with name sub1 and DisplayName Sub-Menu for Skype
.NOTES
   NAME: New-Menu
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding()]
[OutputType([PSCustomObject])]
Param
(
    [Parameter(Mandatory)]
    [string]
    $Name
    ,
    [string]
    $DisplayName
    ,
    [switch]
    $IsMainMenu
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{
    $newMenu = [PSCustomObject]@{
        Name = "$Name"
        DisplayName = "$DisplayName"
        IsMainMenu = $IsMainMenu
        MenuItems = New-Object -TypeName System.Collections.ArrayList
    }

    $currentMainMenu = Get-Menu -MainMenu

    if ($PSBoundParameters.ContainsKey("IsMainMenu"))
    {        
        if ($currentMainMenu)
        {
            Write-Error -Message "$f -  You can only have one Main Menu. Currently [$($currentMainMenu.Name)] is your main menu"    
            break        
        }      
    }

    if (-not $currentMainMenu)
    {
        $newMenu.IsMainMenu = $true
    }

    write-Verbose -Message "Creating menu [$Name]"
    $null = $script:Menus.Add($newMenu)
    $newMenu
}

END
{

}
}

function New-MenuItem
{
<#
.Synopsis
   Create a new Menu-Item for a Menu.
.DESCRIPTION
   Menu-Items are the action elements of the Menu. You add Menu-Items to a Menu. 
.EXAMPLE
   C:> New-MenuItem -Name "PasswordReset" -DisplayName "Reset a user password" -Action { Set-UserPassword }
   
   This will create a new Menu-Item. 
   Since no MenuId is specified, it return the new object to the console. The switch parameter 
   DisableConfirm is not specified and the user will have to confirm the invokation after it 
   has been selected.
.EXAMPLE
   C:> $menu = Get-Menu -Name sub1
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> $menu | New-MenuItem @newMenuItem
   
   This will create a new Menu-Item for the menu named sub1. The Menu-object is piped into the New-MenuItem cmdlet.
   It will invoke a custom cmdlet Unlock-UserObject and it will not confirm with the user before invokation.
.EXAMPLE
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> New-Menu -Name "sub1" -DisplayName "Sub-Menu for Skype" | New-MenuItem @newMenuItem
   
   This will create a new Sub-Menu and add the UnlockUser Menu-Item to it using the pipeline.
   It will invoke a custom cmdlet Unlock-UserObject and it will not confirm with the user before invokation.
.EXAMPLE
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Show-Command -Name Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> New-Menu -Name "sub1" -DisplayName "Sub-Menu for Skype" | New-MenuItem @newMenuItem
   
   This will create a new Sub-Menu and add the UnlockUser Menu-Item to it using the pipeline.
   It will invoke the Show-Command cmdlet which will show a windows form with the parameters of the custom 
   cmdlet Unlock-UserObject. It will not confirm with the user before invokation. The user may cancel the
   windows form without executing the cmdlet.
.EXAMPLE
   C:> $mainMenu = New-Menu -Name Main -DisplayName "Main Menu" -IsMainMenu
   C:> $newMenuItem = @{
           Name = "UnlockUser"
           DisplayName = "Unlock a user"
           Action = { Show-Command -Name Unlock-UserObject }
           DisableConfirm = $true
       }
   C:> $item = New-MenuItem $newMenuItem
   C:> $item | Add-MenuItem -Menu Main

   This will create a new Sub-Menu and add the UnlockUser Menu-Item to it using the pipeline.
.NOTES
   NAME: New-MenuItem
   AUTHOR: Tore Groneng @toregroneng tore.groneng@gmail.com
   LASTEDIT: Aug 2016
   KEYWORDS: General scripting Controller Menu   
#>
[cmdletbinding(DefaultParameterSetName="none")]
[OutputType([PSCustomObject])]
Param
(
    [string]
    $Name
    ,
    [string]
    $DisplayName
    ,
    [string]
    $Description
    ,
    [scriptblock]
    $Action
    ,    
    [switch]
    $DisableConfirm
    ,
    [switch]
    $DisableMultiSelect
    ,    
    [Parameter(ParameterSetName="ByName")]
    [string]
    $MenuName
    ,
    [Parameter(ValueFromPipeline, ParameterSetName="ByObject")]
    [PSCustomObject]
    $MenuObject
)

BEGIN 
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{
    $menuItem = [PSCustomObject]@{        
        Name = "$Name"
        DisplayName = "$DisplayName"
        Description = "$Description"
        Action = $Action
        ConfirmBeforeInvoke = -not $DisableConfirm
        DisableMultiSelect = $DisableMultiSelect
    }

    if ($PSBoundParameters.ContainsKey("MenuName"))
    {
        $MenuObject = Get-Menu -Name $MenuName
    }

    if ($PSBoundParameters.ContainsKey("MenuObject") -or $MenuObject)
    {
        $menuIndex = $script:Menus.IndexOf($MenuObject)
        $null = $script:Menus[$menuIndex].MenuItems.Add($menuItem)
    }

    #

    #if ($menuIndex -eq -1)
    #{
    #    throw "$f - Error, unable to find menu"
    #}

    #
    $menuItem
}

END
{
    Write-Verbose -Message "$f - END"
}
}

function Remove-MenuItem
{
<#
.Synopsis
   Remove a Menu Item from a menu.
.DESCRIPTION
   Remove a Menu Item from a menu by specifying the menu name and item name.
.EXAMPLE
   C:> Remove-MenuItem -MenuName main -ItemName "UnlockUser"
   
   This will remove the UnlockUser menu item from the main menu.
.EXAMPLE
   C:> Remove-MenuItem -MenuName subMenu -ItemName "Item1"
   
   This will remove the Item1 menu item from the subMenu.
.NOTES
   NAME: Remove-MenuItem
   AUTHOR: Thomas Edward
   KEYWORDS: General scripting Controller Menu
#>
[cmdletbinding()]
Param
(
    [Parameter(Mandatory)]
    [string]
    $MenuName
    ,
    [Parameter(Mandatory)]
    [string]
    $ItemName
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"
}

PROCESS
{
    Write-Verbose "Getting menu: $MenuName"
    $menuObject = Get-Menu -Name "$MenuName"
    
    if ($menuObject)
    {
        Write-Verbose "Found menu: $($menuObject.Name)"
        $itemToRemove = $null
        
        foreach ($item in $menuObject.MenuItems)
        {
            if ($item.Name -eq $ItemName)
            {
                $itemToRemove = $item
                break
            }
        }
        
        if ($itemToRemove)
        {
            $menuIndex = $script:Menus.IndexOf($menuObject)
            Write-Verbose "Menu index: $menuIndex"
            if ($menuIndex -ge 0)
            {
                $null = $script:Menus[$menuIndex].MenuItems.Remove($itemToRemove)
                Write-Verbose "Successfully removed item: $ItemName"
            }
        }
        else
        {
            Write-Warning -Message "$f - Menu item [$ItemName] not found in menu [$MenuName]"
        }
    }
    else
    {
        Write-Error -Message "$f - Menu [$MenuName] not found"
    }
}

END
{
    Write-Verbose -Message "$f - END"
}
}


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
    The maximum width of the menu.
.PARAMETER MaxHeight
    The maximum height of the menu.
.EXAMPLE
    Set-MenuOption -MenuFillChar "#" -MenuFillColor [ConsoleColor]::Blue
.NOTES
    NAME: Set-MenuOption
    KEYWORDS: General scripting Controller Menu
#>
function Set-MenuOption
{
[cmdletbinding()]
Param
(
    [string]
    $MenuFillChar = "*"
    ,
    [ConsoleColor]
    $MenuFillColor = [consolecolor]::white
    ,
    [string]
    $Heading = "[Heading not set]"
    ,
    [ConsoleColor]
    $HeadingColor = [consolecolor]::white
    ,
    [string]
    $SubHeading = "[SubHeading not set]"
    ,
    [ConsoleColor]
    $SubHeadingColor = [consolecolor]::white
    ,
    [string]
    $FooterText
    ,
    [ConsoleColor]
    $FooterTextColor = [consolecolor]::white
    ,
    [consolecolor]
    $MenuItemColor = [consolecolor]::white
    ,
    [consolecolor]
    $MenuNameColor = [consolecolor]::white
    ,
    [int]
    $MaxWidth = 80
    ,
    [int]
    $MaxHeight = 80
)

BEGIN
{
    $f = $MyInvocation.InvocationName
    Write-Verbose -Message "$f - START"

    foreach ($key in $PSBoundParameters.Keys)
    {
        Write-Verbose -Message "$f -  Setting [$key] to value $($PSBoundParameters.$key)"
        $script:MenuOptions.$key = $PSBoundParameters.$key
    }
    
    if ([string]::IsNullOrEmpty($script:MenuOptions.FooterText))
    {        
        
        if ($IsLinux -eq $true -or $IsMacOS -eq $true)
        {
            $currentUser = $env:USER
            if ([string]::IsNullOrWhiteSpace($currentUser))
            {
                $currentUser = $env:HOME
            }
            $script:MenuOptions.FooterText = "$(Get-date) - Running as $currentUser"
        }
        else 
        {
            $script:MenuOptions.FooterText = "$(Get-date) - Running as $([System.Security.Principal.WindowsIdentity]::GetCurrent().Name)"
        }
    }
}

END
{
    Write-Verbose -Message "$f - END"
}
}

function Show-ListMenu
{
<#
.Synopsis
    Display a menu from a list of strings and return the selected object.

.DESCRIPTION
    Creates and displays a menu using a list of strings as menu items.
    When the user selects an item, returns the object at that same position
    from the objects array.

.PARAMETER MenuItems
    Array of strings to display as menu options.

.PARAMETER Objects
    Array of objects corresponding to each menu item. The selected item's
    return value will be the object at the same position as the selected string.

.PARAMETER MenuName
    Optional name for this menu display. Defaults to "ListMenu".

.PARAMETER Force
    Passed through to Show-Menu to suppress confirmation prompts.

.PARAMETER LastResult
    OPTIONAL. The result of the last executed menu item.
.PARAMETER Multi
    OPTIONAL. If set, allows multiple selections in the menu.
.EXAMPLE
    $items = @(
        [pscustomobject]@{Name=""; DisplayName="Option 1"; Value=1; DisableMultiSelect=$false},
        [pscustomobject]@{Name=""; DisplayName="Option 2"; Value=2; DisableMultiSelect=$false},
        [pscustomobject]@{Name=""; DisplayName="Option 3"; Value=3; DisableMultiSelect=$false},
        [pscustomobject]@{Name=""; DisplayName="Cancel"; Value=$null; DisableMultiSelect=$true}
    )
    $selectedUser = Show-ListMenu -MenuItems $items

.NOTES
    NAME: Show-ListMenu
    KEYWORDS: General scripting Controller Menu List
#>
    [CmdletBinding()]
    Param
    (
        [Parameter(Mandatory)]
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
        [pscustomobject]
        $LastResult = @()
    )

    # Create a temporary menu with the items
    New-Menu -Name $MenuName -DisplayName $MenuName | Out-Null

    # Build a hashtable to store object references by item name
    $objectMap = @{}

    # Create menu items dynamically
    for ($i = 0; $i -lt $MenuItems.Count; $i++)
    {
        $itemName = "Item$i"
        # Store the object reference
        $objectMap[$itemName] = $MenuItems[$i].Value

        # Create action that returns the item name so we can look up the object
        $menuItem = New-MenuItem -Name $itemName -DisplayName $MenuItems[$i].DisplayName -DisableMultiSelect:$MenuItems[$i].DisableMultiSelect -DisableConfirm -Action {
            #need to fix this again
            param($menuItem)
            $menuItem.Name
        }

        Add-MenuItem -Menu $MenuName -MenuItem $menuItem
    }

    # Display menu and return the selected object
    try
    {
        $result = $LastResult
        while ($true)
        {
            $result = Show-Menu -MenuName $MenuName -Force:$Force -LastResult $result -Multi:$Multi

            if ($result -is [PSCustomObject] -and $result.menu)
            {
                if ($result.menu -eq "back" -or $result.menu -eq "main") { break }
                if ($result.menu -eq "exit") { exit }
            }
            elseif ($result -is [string] -and $objectMap.ContainsKey($result))
            {
                # Return the object at the selected index
                $selectedObject = $objectMap[$result]
                break
            }
            elseif ($result -is [array] -and $Multi)
            {
                $selectedObjects = @()
                foreach ($itemName in $result)
                {
                    if ($objectMap.ContainsKey($itemName))
                    {
                        $selectedObjects += $objectMap[$itemName]
                    }
                }
                if ($selectedObjects.Count -gt 0)
                {
                    $selectedObject = $selectedObjects
                    break
                }
            }
             else
            {
                Write-Warning "Unexpected menu result: $result"
            }
        }
    }
    finally
    {
        # Clean up: remove all menu items
        foreach ($itemName in $objectMap.Keys)
        {
            Remove-MenuItem -MenuName $MenuName -ItemName $itemName -ErrorAction SilentlyContinue
        }

        # Delete the menu
        $menuToRemove = $script:Menus | Where-Object { $_.Name -eq $MenuName }
        if ($menuToRemove)
        {
            $null = $script:Menus.Remove($menuToRemove)
        }
    }

    # Return the selected object
    if ($selectedObject)
    {
        Write-Output $selectedObject
    }
}


$script:SelectedItems = [System.Collections.ArrayList]@()
$global:Display = @{}
<#
.Synopsis
    Displays a menu and handles user selection.
.DESCRIPTION
    This function displays a menu with the specified name and allows the user to select an option.
.PARAMETER InvokeItem
    The index of the menu item to invoke.
.PARAMETER Force
    Forces the execution of the selected menu item without confirmation.
.PARAMETER MenuName
    The name of the menu to display.
.PARAMETER LastResult
    OPTIONAL. The result of the last executed menu item.
.PARAMETER Multi
    OPTIONAL. If set, allows multiple selections in the menu.
.EXAMPLE
    Show-Menu -MenuName Main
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
        [PSCustomObject]$LastResult = @{},
        [switch]$Multi
    )

    BEGIN
    {
        $f = $MyInvocation.InvocationName
        Write-Verbose -Message "$f - START"

        $mainMenu = Get-Menu -MainMenu
        if (-not $mainMenu)
        {
            Write-Warning -Message "Please add a menu first using the New-Menu cmdlet"
            return
        }
    }

    PROCESS
    {
        if ($PSBoundParameters.ContainsKey('InvokeItem'))
        {
            $menuSelected = (Get-Menu -Name $MenuName).MenuItems[$InvokeItem]
            if ($menuSelected)
            {
                if ($menuSelected.ConfirmBeforeInvoke -and -not $Force)
                {
                    $Continue = Read-Host -Prompt "Are you sure you want to execute [$($menuSelected.Name)] Y/N?"
                    if ($Continue -ne 'y') { Write-Host "Execution aborted" -ForegroundColor DarkYellow; return }
                }

                if ($menuSelected.Action)
                {
                    Write-Host "Invoking [$($menuSelected.Name)]" -ForegroundColor DarkYellow
                    if ($menuSelected.Action.Ast.ParamBlock.Parameters.Count -gt 0) {
                        $actionResult = $menuSelected.Action.Invoke($menuSelected)
                    } else {
                        $actionResult = $menuSelected.Action.Invoke()
                    }
                    Write-Host "Invoke DONE!" -ForegroundColor DarkYellow
                    return $actionResult
                }
            }
            return
        }
    }

    END
    {
        $MaxWidth = $script:MenuOptions.MaxWidth
        $MaxHeight = $script:MenuOptions.MaxHeight
        #Adjust for the input line
        $MaxHeight = $MaxHeight - 1
        function Get-MenuLine
        {
            Param(
                [string]$Text,
                [ConsoleColor]$Color = [System.ConsoleColor]::White,
                [bool]$IsMenuItem = $false
            )

            if ($IsMenuItem)
            {
                $lineText = ' ' + $Text + ' ' * (($MaxWidth - 1) - ($Text.Length + 1) - 1)
            }
            else
            {
                $textLength = $Text.Length
                $padding = [Math]::Floor((($MaxWidth - 2) - $textLength) / 2)
                $lineText = ' ' * $padding + $Text + ' ' * (($MaxWidth - 1) - ($padding + $textLength) - 1)
            }

            [pscustomobject]@{ Text = $lineText; Color = $Color }
        }

        function New-MenuLines
        {
            Param(
                [PSCustomObject]$Menu,
                [int]$SelectedIndex,
                [int]$ScrollOffset = 0
            )

            $menuLines = New-Object System.Collections.ArrayList
            $menuIndex  = $script:Menus.IndexOf($Menu)
            $menuFrame  = $script:MenuOptions.MenuFillChar * ($MaxWidth - 2)
            $menuEmpty  = ' ' * ($MaxWidth - 2)
            
            #Prepare display lines for footer
            if ($global:Display.Count -gt 0) {
                $DisplayRaw = "| " + (($global:Display.GetEnumerator() | ForEach-Object { "$($_.Key): $($_.Value)" }) -join " | ") + " |"
            } else {
                $DisplayRaw = ""
            }
            $displayLines = [System.Collections.ArrayList]::new()
            $DisplayRawLength = $DisplayRaw.Length
            if ($DisplayRawLength -le $MaxWidth - 4) {
                $displayLines.Add($DisplayRaw) | Out-Null
            } else {
                # If the raw display string is too long to fit on one line, split it into multiple lines
                $currentLine = ""
                foreach ($part in $DisplayRaw.Split("|"))
                {
                    if ($part.Trim().Length -eq 0) { continue }
                    # If we have already filled half the available height with display lines, stop adding more to avoid pushing menu content off the screen
                    if ($displayLines.Count -gt $script:availableHeight / 2) {
                        break
                    }
                    # If adding the next part would exceed the max width split the line
                    if ($currentLine.Length + $part.Length + 3 -gt $MaxWidth - 10) {
                        $newPart = $part.SubString(0, $MaxWidth - 10 - $currentLine.Length) + "..."
                        $currentLine += " | " + $newPart
                        $displayLines.Add($currentLine) | Out-Null
                        $nextLineLength = $part.Length - $newPart.Length
                        $nextLineLength = if ($nextLineLength -gt $MaxWidth - 10) { $MaxWidth - 10 } else { $nextLineLength }
                        $currentLine = "..." + $part.SubString($newPart.Length- 3, $nextLineLength).Trim()                        
                    } else {
                        $currentLine += " | " + $part
                    }
                }
                if ($currentLine.Length -gt 0) { $displayLines.Add($currentLine + " |") | Out-Null }
            }

            $script:availableHeight = $script:availableHeight - $displayLines.Count

            # Header block
            $menuLines.Add((Get-MenuLine -Text $menuFrame -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            $menuLines.Add((Get-MenuLine -Text $Menu.DisplayName -Color $script:MenuOptions.MenuNameColor)) | Out-Null
            $menuLines.Add((Get-MenuLine -Text $script:MenuOptions.Heading -Color $script:MenuOptions.HeadingColor)) | Out-Null
            $menuLines.Add((Get-MenuLine -Text $script:MenuOptions.SubHeading -Color $script:MenuOptions.SubHeadingColor)) | Out-Null
            $menuLines.Add((Get-MenuLine -Text $menuFrame -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            
            
            # Body item lines
            $menuLines.Add((Get-MenuLine -Text $menuEmpty -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            $counter = 0
            
            if ($Menu.MenuItems.Count -eq 0)
            {
                $menuLines.Add((Get-MenuLine -Text "[No items in this menu]" -IsMenuItem $true -Color DarkYellow)) | Out-Null
                for ($i = 0; $i -lt $script:availableHeight - 1 ; $i++)
                {
                    $menuLines.Add((Get-MenuLine -Text $menuEmpty -Color $script:MenuOptions.MenuFillColor)) | Out-Null
                }
            }
            # Calculate which items to show based on scroll offset
            # If only 1 item is over the limit, include it (pointless to scroll for just 1)
            $remainingItems = $Menu.MenuItems.Count - ($ScrollOffset + $script:availableHeight)
            $endIndex = if ($remainingItems -eq 1) { $Menu.MenuItems.Count } else { [Math]::Min($ScrollOffset + $script:availableHeight, $Menu.MenuItems.Count) }
            $itemsToShow = if ($Menu.MenuItems.Count -gt 0) { @($Menu.MenuItems[$ScrollOffset..($endIndex - 1)]) } else { @() }
            foreach ($item in $itemsToShow)
            {
                if ($counter -ge $script:availableHeight) { break }
                $menuItemIndex = $script:Menus[$menuIndex].MenuItems.IndexOf($item)
                $DisplayItemIndex = $menuItemIndex + 1
                $DisplayText = "$DisplayItemIndex. $($item.DisplayName)"

                if ($menuItemIndex -eq $SelectedIndex)
                {
                    $menuLines.Add((Get-MenuLine -Text ">> $DisplayText <<" -IsMenuItem $true -Color DarkGreen)) | Out-Null
                }
                elseif ($script:SelectedItems.Contains($menuItemIndex))
                {
                    $menuLines.Add((Get-MenuLine -Text "   $DisplayText   " -IsMenuItem $true -Color DarkGreen)) | Out-Null
                }
                else
                {
                    $menuLines.Add((Get-MenuLine -Text "   $DisplayText   " -IsMenuItem $true -Color $script:MenuOptions.MenuItemColor)) | Out-Null
                }

                $counter++
            }

            if (($ScrollOffset + $counter) -lt $Menu.MenuItems.Count)
            {
                $truncated = $Menu.MenuItems.Count - ($ScrollOffset + $counter)
                if ($truncated -gt 1)
                {
                    $menuLines.Add((Get-MenuLine -Text "   [and $truncated more items]" -IsMenuItem $true -Color DarkGray)) | Out-Null
                }
                elseif ($truncated -eq 1)
                {
                    # Show the last remaining item instead of truncation message
                    $lastItem = $Menu.MenuItems[$Menu.MenuItems.Count - 1]
                    $lastItemIndex = $Menu.MenuItems.Count - 1
                    $DisplayText = "$($Menu.MenuItems.Count). $($lastItem.DisplayName)"
                    if ($lastItemIndex -eq $SelectedIndex)
                    {
                        $menuLines.Add((Get-MenuLine -Text ">> $DisplayText <<" -IsMenuItem $true -Color DarkGreen)) | Out-Null
                    }
                    elseif ($script:SelectedItems.Contains($lastItemIndex))
                    {
                        $menuLines.Add((Get-MenuLine -Text "   $DisplayText   " -IsMenuItem $true -Color DarkGreen)) | Out-Null
                    }
                    else
                    {
                        $menuLines.Add((Get-MenuLine -Text "   $DisplayText   " -IsMenuItem $true -Color $script:MenuOptions.MenuItemColor)) | Out-Null
                    }
                    $counter++
                }
            }

            $fillLimit = if ($Menu.MenuItems.Count -gt $script:availableHeight) { $script:availableHeight } else { $script:availableHeight + 1 }
            while ($counter -lt $fillLimit -and $Menu.MenuItems.Count -gt 0)
            {
                $menuLines.Add((Get-MenuLine -Text $menuEmpty -Color $script:MenuOptions.MenuFillColor)) | Out-Null
                $counter++
            }

            $menuLines.Add((Get-MenuLine -Text $menuEmpty -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            # Footer block
            $menuLines.Add((Get-MenuLine -Text $menuFrame -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            
            foreach ($displayText in $displayLines)
            {
                $menuLines.Add((Get-MenuLine -Text $displayText -Color $script:MenuOptions.FooterTextColor)) | Out-Null
            }
            # $menuLines.Add((Get-MenuLine -Text $script:MenuOptions.FooterText -Color $script:MenuOptions.FooterTextColor)) | Out-Null
            # $menuLines.Add((Get-MenuLine -Text $menuEmpty -Color $script:MenuOptions.MenuFillColor)) | Out-Null
            $menuLines.Add((Get-MenuLine -Text $menuFrame -Color $script:MenuOptions.MenuFillColor)) | Out-Null

            return $menuLines
        }

        $menu = if ($PSBoundParameters.ContainsKey('MenuName')) { Get-Menu -Name $MenuName } else { Get-Menu -MainMenu }
        if (-not $menu) { Write-Error -Message "$f - Could not find menu"; return }

        $selectedIndex = 0
        $scrollOffset = 0
        $maxItems = $menu.MenuItems.Count
        $oldCursor = [Console]::CursorVisible
        [Console]::CursorVisible = $false
        while ($true)
        {
            $headerFooterLines = 13
            $script:availableHeight = [Math]::Max(3, $MaxHeight - $headerFooterLines)
            
            $menuLines = New-MenuLines -Menu $menu -SelectedIndex $selectedIndex -ScrollOffset $scrollOffset
            [Console]::SetCursorPosition(0,0)

            foreach ($line in $menuLines)
            {
                Write-Host -Object $script:MenuOptions.MenuFillChar -ForegroundColor $script:MenuOptions.MenuFillColor -NoNewline
                Write-Host -Object $line.Text -ForegroundColor $line.Color -NoNewline
                Write-Host -Object $script:MenuOptions.MenuFillChar -ForegroundColor $script:MenuOptions.MenuFillColor
            }

            $inputLine = if($Multi) { "Use UP/DOWN arrows to navigate, ENTER to select, SPACE to toggle selection" } else { "Use UP/DOWN arrows to navigate, ENTER to select" }
            $inputLinePadded = $inputLine + ' ' * ($MaxWidth - $inputLine.Length)
            Write-Host $inputLinePadded -ForegroundColor Yellow
            $empty  = ' ' * $MaxWidth
            if ([bool]($lastResult.PSobject.Properties.name -match "menu") -or $lastResult -eq $null) {
                Write-Host $empty
            } else {
                $resultString = "$lastResult"
                if ($MaxWidth - 8 - $resultString.Length -gt 0) {
                    $fillResponseSpace = ' ' * ($MaxWidth - 8 - $resultString.Length)
                } else {
                    $resultString = $resultString.Substring(0, $MaxWidth - 11) + "..."
                    $fillResponseSpace = ''
                }
                Write-Host "DONE=>[$resultString]$fillResponseSpace"
            }
            $yPosition = $menuLines.Count + 1
            $currentPosition = $Host.UI.RawUI.CursorPosition.Y
            [Console]::SetCursorPosition(0,[Math]::Min($yPosition,$currentPosition))
            $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            # Calculate actual visible range to match what New-MenuLines displays
            $remainingItems = $menu.MenuItems.Count - ($scrollOffset + $script:availableHeight)
            $endIndex = if ($remainingItems -eq 1) { $menu.MenuItems.Count } else { [Math]::Min($scrollOffset + $script:availableHeight, $menu.MenuItems.Count) }
            $visibleRangeStart = $scrollOffset
            $visibleRangeEnd = $endIndex - 1

            # Handle up arrow
            if ($key.VirtualKeyCode -eq 38)
            {
                $newIndex = if ($selectedIndex -eq 0) { $maxItems - 1 } else { $selectedIndex - 1 }
                # Only scroll if at top of visible range (but not wrapping from 0)
                if ($selectedIndex -eq $visibleRangeStart -and $selectedIndex -gt 0)
                {
                    $scrollOffset = $newIndex
                }
                # Handle wrapping to end of list
                elseif ($selectedIndex -eq 0 -and $newIndex -eq $maxItems - 1)
                {
                    $scrollOffset = [Math]::Max(0, $maxItems - $script:availableHeight - 1)
                }
                $selectedIndex = $newIndex
            }
            # Handle left arrow - move up by available height / 2
            elseif ($key.VirtualKeyCode -eq 37) { 
                # Move by available height / 2 up the list on left arrow
                $newIndex = [Math]::Max($selectedIndex - [Math]::Floor($script:availableHeight / 2), 0)
                # Only scroll if at top of visible range (but not wrapping from 0)
                if (($selectedIndex -le $visibleRangeStart -or $newIndex -lt $visibleRangeStart) -and $selectedIndex -gt 0)
                {
                    $scrollOffset = $newIndex
                }
                $selectedIndex = $newIndex
            }
            # Handle down arrow
            elseif ($key.VirtualKeyCode -eq 40)
            {
                $newIndex = if ($selectedIndex -eq $maxItems - 1) { 0 } else { $selectedIndex + 1 }
                # Only scroll if at bottom of visible range (but not wrapping to 0)
                if ($selectedIndex -eq $visibleRangeEnd -and $selectedIndex -lt $maxItems - 2)
                {
                    $scrollOffset = [Math]::Max(0, $newIndex - $script:availableHeight + 1)
                }
                # Handle wrapping to start of list
                elseif ($selectedIndex -eq $maxItems - 1 -and $newIndex -eq 0)
                {
                    $scrollOffset = 0
                }
                $selectedIndex = $newIndex
            }
            # Handle right arrow - move down by available height / 2
            elseif ($key.VirtualKeyCode -eq 39) { 
                # Move by available height / 2 down the list on right arrow
                $newIndex = [Math]::Min($selectedIndex + [Math]::Floor($script:availableHeight / 2), $maxItems - 1)
                # Only scroll if at bottom of visible range (but not wrapping to 0)
                if (($selectedIndex -ge $visibleRangeEnd -or $newIndex -ge $visibleRangeEnd) -and $selectedIndex -lt $maxItems - 2)
                {
                    $scrollOffset = [Math]::Max(0, $newIndex - $script:availableHeight + 1)
                    if ($newIndex -eq $maxItems - 1) {
                        $scrollOffset = if ($scrollOffset -gt 0) { $scrollOffset - 1 } else { 0 }
                    }
                }
                $selectedIndex = $newIndex
            }
            # Handle enter or space
            elseif ($key.VirtualKeyCode -eq 13 -or $key.VirtualKeyCode -eq 32) { 
                if ($Multi -and $menu.MenuItems[$selectedIndex].DisableMultiSelect -ne $true) {
                    #Toggle selection of the current item on space, but only invoke on enter
                    if ($key.VirtualKeyCode -eq 32) {
                        if($script:SelectedItems.Contains($selectedIndex)) {
                            $script:SelectedItems.Remove($selectedIndex) | Out-Null
                        } else {
                            $script:SelectedItems.Add($selectedIndex) | Out-Null
                        }
                    }
                    if ($key.VirtualKeyCode -eq 13) {
                        # If enter is pressed, invoke and return all selected items
                        if ($script:SelectedItems.Count -eq 0) { $script:SelectedItems.Add($selectedIndex) | Out-Null }
                        $results = @()
                        foreach ($index in $script:SelectedItems) {
                            $item = $menu.MenuItems[$index]
                            if ($item.Action) {
                                if ($item.Action.Ast.ParamBlock.Parameters.Count -gt 0) {
                                    $actionResult = $item.Action.Invoke($item)
                                } else {
                                    $actionResult = $item.Action.Invoke()
                                }
                                $results += $actionResult
                            } else {
                                $results += $item.DisplayName
                            }
                        }
                        if ($results.Count -gt 0) {
                            [Console]::CursorVisible = $oldCursor
                            $script:SelectedItems.Clear()
                            return $results
                        }
                    }
                } else {
                    $script:SelectedItems.Clear()
                    break
                }
            }
        }
        [Console]::CursorVisible = $oldCursor
        $actionItemSelectionIndex = $selectedIndex
        $menuSelected = $menu.MenuItems[$actionItemSelectionIndex]

        if ($menuSelected)
        {
            if ($menuSelected.ConfirmBeforeInvoke)
            {
                $Continue = Read-Host -Prompt "Are you sure you want to execute [$($menuSelected.Name)] Y/N?"
                if ($Continue -ne 'y') { Write-Host "Execution aborted" -ForegroundColor DarkYellow; return }
            }

            if ($menuSelected.Action)
            {
                Write-Verbose "Invoking [$($menuSelected.Name)]"
                if ($menuSelected.Action.Ast.ParamBlock.Parameters.Count -gt 0) {
                    $actionResult = $menuSelected.Action.Invoke($menuSelected)
                } else {
                    $actionResult = $menuSelected.Action.Invoke()
                }
                Write-Verbose "Invoke DONE!"
                if ($actionResult) { 
                    Write-Output $actionResult                    
                }
            }
        }

        Write-Verbose -Message "$f - END"
    }
}

function Show-SubMenu
{
<#
.Synopsis
    Show a sub-menu and keep it running until an item returns "exit".
.DESCRIPTION
    Wraps Show-Menu so that the sub-menu stays on screen after each action,
    just like the main menu does. The loop only ends when a menu item's
    Action scriptblock returns the string "exit" (case-insensitive).

    This means "Back" / "Return" items in a sub-menu simply need to do:
        Action = { "exit" }
    …and Show-SubMenu will return control to the caller (typically the
    parent menu's action scriptblock), which then allows the parent menu's
    own while-loop to redraw itself.

    Any non-"exit" return value is written to the pipeline so callers can
    still capture results:
        $picked = Show-SubMenu -MenuName "ColorPicker"

.PARAMETER MenuName
    The Name of the sub-menu to display (as set with New-Menu -Name).

.PARAMETER Force
    Passed through to Show-Menu to suppress confirmation prompts.

.EXAMPLE
    # "Back" item – just return "exit"
    $backItem = New-MenuItem -Name "Back" -DisplayName "< Back" -DisableConfirm -Action { "exit" }

    # Parent menu item that opens the sub-menu and waits for it to finish
    $openSub = New-MenuItem -Name "OpenSub" -DisplayName "Open Sub-Menu" -DisableConfirm -Action {
        $result = Show-SubMenu -MenuName "MySubMenu"
        # $result holds the last non-exit return value, if any
    }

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

    $lastResult = $null
    $menuObj = Get-Menu -Name $MenuName
    $IsMainMenu = $menuObj.IsMainMenu -eq $true

    while ($true)
    {
        $result = Show-Menu -MenuName $MenuName -Force:$Force -LastResult $lastResult


        $lastResult = $result

        if ($result -is [PSCustomObject] -and $result.menu)
        {
            if ($result.menu -eq "back" -and -not $IsMainMenu) { 
                $result.menu = "this"
                break
            }
            if ($result.menu -eq "main" -and -not $IsMainMenu) { break }
            if ($result.menu -eq "exit") { exit }
        }
    }

    Write-Output $lastResult
}


