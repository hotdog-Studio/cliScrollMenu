# All the menus that have been created with New-Menu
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

# Items that can be added to a menu with Add-BuiltInMenuItem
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

# Escape codes for the console colours. The menu is drawn as one big string so the
# colours have to be in the text, Write-Host -ForegroundColor is no use for that
$esc = [char]27
$script:ColorCodes = @{
    Black    = "$esc[30m"; DarkRed = "$esc[31m"; DarkGreen = "$esc[32m"; DarkYellow = "$esc[33m"
    DarkBlue = "$esc[34m"; DarkMagenta = "$esc[35m"; DarkCyan = "$esc[36m"; Gray = "$esc[37m"
    DarkGray = "$esc[90m"; Red = "$esc[91m"; Green = "$esc[92m"; Yellow = "$esc[93m"
    Blue     = "$esc[94m"; Magenta = "$esc[95m"; Cyan = "$esc[96m"; White = "$esc[97m"
}

# How many Show-SubMenu's are open inside each other, and where the user asked to go
# ("main" or "exit") when that is further back than the menu they are in
$script:MenuDepth = 0
$script:MenuNavigation = $null

# If the C# for the terminal of Invoke-MenuCommand could be loaded. Not known until the first
# command is run, see Initialize-MenuTerminal
$script:MenuTerminalReady = $null

# Shown in the footer of every menu, see the README. A script can have filled it in
# before the module gets loaded, so only make it when its not there
if ($global:Display -isnot [System.Collections.IDictionary]) { $global:Display = @{} }

foreach ($folder in "Private", "Functions")
{
    foreach ($file in (Get-ChildItem -Path (Join-Path -Path $PSScriptRoot -ChildPath $folder) -Filter *.ps1))
    {
        . $file.FullName
    }
}
