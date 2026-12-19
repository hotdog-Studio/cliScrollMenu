# CliScrollMenu – Interactive Scrolling Menus for PowerShell

[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/CliScrollMenu)](https://www.powershellgallery.com/packages/CliScrollMenu)
[![PowerShell Gallery Downloads](https://img.shields.io/powershellgallery/dt/CliScrollMenu)](https://www.powershellgallery.com/packages/CliScrollMenu)

A PowerShell module for building interactive, scrollable CLI menus with nested sub-menus, multi-select lists, and a live display area in the footer.

## Design goals

1. Scrollable menus for large item lists
2. Declarative menu construction
3. Built-in sub-menu navigation (back / main / exit)
4. Multi-select list menus
5. A configurable footer display area to surface state to the user
6. Size-aware — fits the console window and follows it when it is resized

## Requirements

Windows PowerShell 5.1 or PowerShell 7.

The menu is drawn with ANSI escape codes, which Windows Terminal and the Windows 10 and 11 console understand. On a console that does not, the screen is cleared for every frame instead and there are no colours.

## Quick start

```powershell
Install-Module -Name CliScrollMenu
Import-Module -Name CliScrollMenu

Set-MenuOption -Heading "My Tool" -SubHeading "v1.0" -MenuFillChar "#" -MenuFillColor DarkYellow
Set-MenuOption -HeadingColor DarkCyan -MenuNameColor DarkGray -SubHeadingColor Green

# 0 = use the whole window
Set-MenuOption -MaxWidth 0 -MaxHeight 0

New-Menu -Name Main -DisplayName "Main Menu" | Out-Null
Add-BuiltInMenuItem -MenuName Main -Item Exit

New-MenuItem -Name "Hello" -DisplayName "Say hello" -DisableConfirm -Action {
    Write-Output "Hello, world!"
} | Add-MenuItem -Menu Main

Clear-Host
Show-SubMenu -MenuName Main
```

## Menu screenshot

![CliScrollMenu](/Bin/cliMenu.png)


## Cmdlet reference

### `Set-MenuOption`

Sets visual and layout options. Only the parameters you pass are updated — call it multiple times to set different groups.

| Parameter | Type | Description |
|---|---|---|
| `-Heading` | string | Title shown at the top of every menu |
| `-HeadingColor` | ConsoleColor | Colour of the heading |
| `-SubHeading` | string | Subtitle shown below the heading |
| `-SubHeadingColor` | ConsoleColor | Colour of the sub-heading |
| `-MenuFillChar` | string | Character used to draw the border (e.g. `#`, `*`) |
| `-MenuFillColor` | ConsoleColor | Colour of the border |
| `-MenuItemColor` | ConsoleColor | Colour of unselected menu items |
| `-MenuNameColor` | ConsoleColor | Colour of the menu display name |
| `-FooterText` | string | Line of text shown at the top of the footer display area |
| `-FooterTextColor` | ConsoleColor | Colour of footer display area text |
| `-MaxWidth` | int | Maximum menu width in columns. Default 80, `0` for the whole window |
| `-MaxHeight` | int | Maximum menu height in rows. Default 80, `0` for the whole window |

```powershell
Set-MenuOption -Heading "Helpdesk" -SubHeading "Contoso" -MenuFillChar "#" -MenuFillColor DarkYellow
Set-MenuOption -HeadingColor DarkCyan -MenuNameColor DarkGray -SubHeadingColor Green -FooterTextColor DarkGray
Set-MenuOption -MaxWidth 0 -MaxHeight 0
```

The menu is never drawn bigger than the console window, whatever the maximum is. `Get-MenuOption` returns the current options.


### `New-Menu`

Creates a new menu. The first menu created becomes the main menu. Menu names have to be unique, creating a second menu with the same name is an error.

```powershell
$mainMenu = New-Menu -Name "Main" -DisplayName "* * * Main Menu * * *"
$subMenu  = New-Menu -Name "SubMenu" -DisplayName "* * * Sub Menu * * *"
```

Returns the menu object, which can be piped to `New-MenuItem`.


### `New-MenuItem`

Creates a menu item and optionally adds it to a menu.

| Parameter | Description |
|---|---|
| `-Name` | Identifier for the item, unique within its menu |
| `-DisplayName` | Label shown to the user |
| `-Action` | ScriptBlock to run when selected |
| `-DisableConfirm` | Skip the "are you sure?" prompt |
| `-DisableMultiSelect` | Prevent this item from being toggled in multi-select mode |
| `-MenuName` | Add directly to this named menu |
| `-MenuObject` | Add directly to this menu object (pipeline) |

```powershell
# Create and add in one line via pipeline
New-Menu -Name Main -DisplayName "Main Menu" | New-MenuItem -Name "Go" -DisplayName "Go somewhere" -DisableConfirm -Action { Write-Output "Going!" }

# Create then add separately
$item = New-MenuItem -Name "Greet" -DisplayName "Say hello" -DisableConfirm -Action { Write-Output "Hello!" }
$item | Add-MenuItem -Menu Main
```

An `-Action` that has a `param()` block gets its own menu item as the first argument.


### `Add-MenuItem`

Adds an existing menu item to a named menu. It is an error if the menu does not exist or already has an item with that name.

```powershell
$item | Add-MenuItem -Menu Main
```


### `Add-BuiltInMenuItem`

Adds a pre-built navigation or utility item to a menu.

| Item key | Display name | Behaviour |
|---|---|---|
| `Exit` | Exit | Closes all menus and returns to your script |
| `GoToParent` | Go Back | Returns to the parent menu |
| `GoToMainMenu` | Go to Main Menu | Jumps to the top-level menu |
| `Timestamp` | Show current date/time | Prints the current timestamp |
| `PSVersion` | Show PowerShell version | Prints the PS version |

```powershell
Add-BuiltInMenuItem -MenuName Main -Item Exit
Add-BuiltInMenuItem -MenuName SubMenu -Item GoToParent
Add-BuiltInMenuItem -MenuName SubMenu -Item GoToMainMenu
Add-BuiltInMenuItem -MenuName SubMenu -Item Exit
```

Use `Get-BuiltInMenuItems` to list all available keys. `Get-BuiltInMenuItem -Item Exit` returns the item without adding it to a menu.


### `Show-SubMenu`

Displays a named menu and keeps it running until the user navigates away. This is the normal way to show any menu — main or sub.

Navigation is fully automatic: `GoToParent` returns to the caller, `GoToMainMenu` unwinds to the top, and `Exit` closes every open menu and returns to the script that showed the first one. Esc does the same as `GoToParent`.

```powershell
# Entry point — show the main menu
Show-SubMenu -MenuName Main

# From inside a menu item's Action block — open a sub-menu and wait
$goToSub = @{
    Name = "GoToSub"
    DisplayName = "Open Sub Menu"
    Action = { Show-SubMenu -MenuName SubMenu }
}
```

`Show-SubMenu` passes the last action result back to the menu so it is visible on screen between selections. It is shown as `DONE=>[...]`. When an action throws, the menu stays open and shows `ERROR=>[...]` with the message. The cursor stays on the item that was run.


### `Show-Menu`

Lower-level function that shows a menu once, runs the selected item and returns what its action returned. Use `Show-SubMenu` for most cases. Use `Show-Menu` directly when you need to control the loop yourself or invoke a specific item programmatically. When `-Multi` is present all selected items will be invoked and the results returned as an array.

Esc runs nothing and returns `[PSCustomObject]@{ menu = "back" }`, the same object the `GoToParent` item returns.

| Parameter | Description |
|---|---|
| `-MenuName` | The menu to display, the main menu when left out |
| `-InvokeItem` | Index of item to invoke directly (no UI) |
| `-Force` | Skip confirmation prompts |
| `-Multi` | Enable multi-select mode (Space to toggle, Enter to confirm) |
| `-LastResult` | Result from the previous action, shown on screen |


### `Show-ListMenu`

Displays a temporary, one-shot selection menu built from an array of objects. Cleans itself up after the user makes a selection.

Each entry in `-MenuItems` is a `[pscustomobject]` with:

| Property | Description |
|---|---|
| `DisplayName` | Label shown to the user |
| `Value` | The object returned when this item is selected |
| `DisableMultiSelect` | Prevent toggling in `-Multi` mode |

```powershell
$items = @(
    [pscustomobject]@{ DisplayName = "Option 1"; Value = 1; },
    [pscustomobject]@{ DisplayName = "Option 2"; Value = 2; },
    [pscustomobject]@{ DisplayName = "Option 3"; Value = 3; },
    [pscustomobject]@{ DisplayName = "Cancel";   Value = $null; DisableMultiSelect = $true  }
)

# Single selection
$choice = Show-ListMenu -MenuItems $items -MenuName "Pick one"

# Multi-select — Space to toggle, Enter to confirm
$choices = Show-ListMenu -MenuItems $items -MenuName "Pick many" -Multi
```

Returns the `Value` of the selected item (or an array of values when using `-Multi`). Nothing is returned when Esc is pressed or the selected item has a `Value` of `$null`.

With `-Multi` every item gets a `[ ]` box in front of it, apart from the ones with `DisableMultiSelect`. If only one item is ticked you get that one value back and not an array, wrap the call in `@()` if you always want an array.

The entries do not have to be objects with a `DisplayName` and a `Value`. A list of strings, files or anything else works too, the entry is shown as text and the selected entry itself is returned.

```powershell
$colour = Show-ListMenu -MenuItems "Red", "Green", "Blue" -MenuName "Pick a colour"
```


### `Invoke-MenuCommand`

Runs a command and shows what it prints where the menu items normally are. The output can be scrolled, also while the command is still running. Ctrl+C stops the command and not your script. When the command has finished or was stopped, the output stays on screen until Enter is pressed.

| Parameter | Description |
|---|---|
| `-Command` | What to run, as text or as a script block. Anything that can be typed at the prompt: a program, a cmdlet, a script |
| `-Title` | Shown at the top of the frame, the command itself when left out |
| `-PassThru` | Return an object with the `Output`, the `ExitCode` and whether it was `Stopped` |

```powershell
Invoke-MenuCommand -Command "ping -n 10 localhost"

# From a menu item
New-MenuItem -Name Pull -DisplayName "Update the repo" -DisableConfirm -MenuName Main -Action {
    Invoke-MenuCommand -Command { git pull } -Title "git pull"
}
```

The command runs in a PowerShell process of its own. It does not see the variables and functions of your script, and it can not ask for input: a program that needs the keyboard or draws its own screen does not work in here. The last 5000 lines of output are kept.


## Keyboard controls

| Key | Action |
|---|---|
| Up arrow | Move selection up, from the first item it goes to the last |
| Down arrow | Move selection down, from the last item it goes to the first |
| Left arrow | Page up (½ screen) |
| Right arrow | Page down (½ screen) |
| Page Up / Page Down | Move a whole screen of items |
| Home / End | Jump to the first / last item |
| Enter | Confirm selection |
| Space | Toggle item (multi-select mode only) |
| Esc | Go back without selecting anything |

While `Invoke-MenuCommand` shows the output of a command, the arrow keys, Page Up / Page Down and Home / End scroll through it, Ctrl+C stops the command, and Enter goes back once it has ended.


## Footer display area

The `$global:Display` hashtable is rendered in the footer of every menu frame. Add or update keys to surface live state to the user — selected files, current settings, or any status you want visible at all times.

```powershell
$global:Display = @{
    Selected = "No item selected"
}

# Update from inside an action
$global:Display.Selected = $selectedFile.FullName
```

Long display strings are wrapped automatically. If the content exceeds half the available height it is truncated to prevent menu items from being pushed off screen.

The keys are shown in alphabetical order. Make `$global:Display` an `[ordered]@{}` hashtable to pick the order yourself. `Set-MenuOption -FooterText` puts a line of text above them.


## Full example

See [Scripts/Example.ps1](Scripts/Example.ps1) for a complete working demo that includes:

- A three-level menu hierarchy (Main → Sub → SubSub)
- A file browser built with `Show-ListMenu`
- Multi-select demo
- `$global:Display` footer showing the currently selected item
- All five built-in menu items

```powershell
Remove-Module -Name CliScrollMenu -ErrorAction SilentlyContinue
Import-Module -Name .\CliScrollMenu.psd1 -Force

$global:Display = @{ Selected = "No item selected" }

Set-MenuOption -Heading "kinda bad file browser" -SubHeading "K.B.F.B" -MenuFillChar "#" -MenuFillColor DarkYellow
Set-MenuOption -HeadingColor DarkCyan -MenuNameColor DarkGray -SubHeadingColor Green -FooterTextColor DarkGray
Set-MenuOption -MaxWidth 0 -MaxHeight 0

New-Menu -Name Main    -DisplayName "* * *       M a i n   M e n u        * * *" | Out-Null
New-Menu -Name SubMenu -DisplayName "* * *         S u b   M e n u        * * *" | Out-Null

# ... add items ...
$goToSubItem = @{
    Name = "GoToSub"
    DisplayName = "Go to Sub Menu (demo of submenu navigation)"
    Action = {  Show-SubMenu -MenuName SubMenu}
}

New-MenuItem @goToSubItem -DisableConfirm | Add-MenuItem -Menu Main
Add-BuiltInMenuItem -MenuName Main    -Item Exit
Add-BuiltInMenuItem -MenuName SubMenu -Item GoToParent
Add-BuiltInMenuItem -MenuName SubMenu -Item GoToMainMenu
Add-BuiltInMenuItem -MenuName SubMenu -Item Exit

Clear-Host
Show-SubMenu -MenuName Main
```


## Tests

The tests are in [Tests/](Tests/) and need [Pester](https://pester.dev) 5 or newer.

```powershell
# Only the first time. Windows comes with an old Pester 3, that is what the two switches are for
Install-Module -Name Pester -Scope CurrentUser -Force -SkipPublisherCheck

Invoke-Pester -Path .\Tests
```

They do not open a menu on your screen. The key presses are faked and the frames the menu would have drawn are checked as text, so they also run where there is no console to look at.


## Building and publishing

Jenkins builds every branch with the [Jenkinsfile](Jenkinsfile): it runs the tests, packages the module, and a green build of `main` is released to the PowerShell Gallery.

The version comes from the git tags and the commit messages, worked out by [Scripts/ci-version.sh](Scripts/ci-version.sh). It takes the newest `vX.Y.Z` tag and looks at the commits since:

| Commit subject | Version |
|---|---|
| `feat: ...` | minor goes up |
| a `!` before the colon (`feat!: ...`) or a `BREAKING CHANGE:` footer | major goes up |
| anything else (`fix:`, `docs:`, `chore:` ...) | patch goes up |

One release is one step, the biggest kind among its commits. Jenkins pushes the tag for it, so never tag by hand, and the `ModuleVersion` in `CliScrollMenu.psd1` stays `0.0.0`.

To do it by hand, `build.ps1` runs the tests and copies the files that make up the module to `Release\CliScrollMenu`, and `publish.ps1` publishes that folder.

```powershell
.\build.ps1 -Version 2.0.1
$env:PSGALLERY_API_KEY = "<your key>"
.\publish.ps1
```

`.\publish.ps1 -Folder .\Release\trial` publishes to a folder and not to the Gallery, to try the publish without a key.


## Credits

Big thank you to the original creators, go check it out: [torgro/cliMenu](https://github.com/torgro/cliMenu).

## Disclaimer

THIS SOFTWARE IS PROVIDED "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
