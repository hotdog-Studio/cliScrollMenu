# CliScrollMenu – Interactive Scrolling Menus for PowerShell

[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/CliScrollMenu)](https://www.powershellgallery.com/packages/CliScrollMenu)
[![PowerShell Gallery Downloads](https://img.shields.io/powershellgallery/dt/CliScrollMenu)](https://www.powershellgallery.com/packages/CliScrollMenu)

A PowerShell module for building interactive, scrollable CLI menus with nested sub-menus, multi-select lists, and a live display area in the footer.

Product page, with screenshots: [hotdog.studio/projects/cli-scroll-menu](https://hotdog.studio/projects/cli-scroll-menu).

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

## Documentation

The documentation is in the [wiki](https://github.com/hotdog-Studio/cliScrollMenu/wiki):

- [User guide](https://github.com/hotdog-Studio/cliScrollMenu/wiki/User-Guide): menus, sub-menus, lists, running a command, the footer and the keys
- [Command reference](https://github.com/hotdog-Studio/cliScrollMenu/wiki/Command-Reference): every command with its parameters
- [How it works](https://github.com/hotdog-Studio/cliScrollMenu/wiki/How-It-Works): what the module does while a menu is on screen
- [Building and publishing](https://github.com/hotdog-Studio/cliScrollMenu/wiki/Building-and-publishing): running the tests and making a release

[Scripts/Example.ps1](Scripts/Example.ps1) is a complete working demo: a file browser with three levels of menus, a multi-select list, the footer display area and all five built-in menu items.

## Credits

Big thank you to the original creators, go check it out: [torgro/cliMenu](https://github.com/torgro/cliMenu).

## Disclaimer

THIS SOFTWARE IS PROVIDED "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
