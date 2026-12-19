# Tests for Show-Menu, Show-SubMenu and Show-ListMenu.
# Nothing in here touches a real console. The private functions that do (Read-MenuKey,
# Write-MenuScreen, Get-WindowSize and Test-VirtualTerminal) are swapped for fakes, so the
# keys come from a queue and everything that would have been drawn ends up in $script:screens.

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"

    # queue up the keys the "user" is going to press, eg Send-Keys DownArrow, Enter
    function Send-Keys
    {
        Param([string[]]$Keys)

        foreach ($key in $Keys)
        {
            $script:keys.Enqueue([ConsoleKey]$key)
        }
    }

    # adds an item to a menu that remembers it ran and returns "ran <name>"
    function Add-TestItem
    {
        Param(
            [string]$Menu,
            [string]$Name,
            [switch]$Confirm,
            [switch]$DisableMultiSelect
        )

        $ran = $script:ran
        $action = { $ran.Add($Name) | Out-Null; "ran $Name" }.GetNewClosure()
        New-MenuItem -Name $Name -DisplayName "Item $Name" -Action $action -MenuName $Menu -DisableConfirm:(-not $Confirm) -DisableMultiSelect:$DisableMultiSelect | Out-Null
    }

    # the frames that were drawn, without the writes that only switch the cursor back on
    function Get-Frames
    {
        @($script:screens | Where-Object { $_ -match "`r`n" })
    }

    # the rows of one frame as plain text
    function Get-ScreenRows
    {
        Param([string]$Screen)

        ($Screen -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "") -split "`r`n"
    }

    # the titles of the menus that were on screen, in the order they were shown
    function Get-VisitedMenus
    {
        $visited = @()
        foreach ($frame in Get-Frames)
        {
            $title = (Get-ScreenRows -Screen $frame)[1].Trim("*", " ")
            if ($visited.Count -eq 0 -or $visited[-1] -ne $title) { $visited += $title }
        }
        $visited
    }
}

Describe "Showing menus" {
    BeforeEach {
        Import-Module $script:manifest -Force
        # the import leaves a footer from an earlier test where it is, start without one
        $global:Display = @{}

        $script:keys = New-Object System.Collections.Queue
        $script:screens = New-Object System.Collections.ArrayList
        $script:ran = New-Object System.Collections.ArrayList

        Mock -ModuleName CliScrollMenu Read-MenuKey {
            # a real menu would sit and wait here forever, fail the test instead
            if ($script:keys.Count -eq 0) { throw "The test ran out of keys" }
            $script:keys.Dequeue()
        }
        Mock -ModuleName CliScrollMenu Write-MenuScreen { $script:screens.Add($Text) | Out-Null }
        Mock -ModuleName CliScrollMenu Get-WindowSize { [pscustomobject]@{ Width = 80; Height = 24 } }
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
        Mock -ModuleName CliScrollMenu Write-Host { }

        New-Menu -Name Main -DisplayName "Main Menu" | Out-Null
    }

    Context "Show-Menu" {
        BeforeEach {
            Add-TestItem -Menu Main -Name A
            Add-TestItem -Menu Main -Name B
            Add-TestItem -Menu Main -Name C
        }

        It "runs the item the user moved to and gives back what it returned" {
            Send-Keys DownArrow, Enter

            Show-Menu -MenuName Main | Should -Be "ran B"
            $script:ran | Should -Be @("B")
        }

        It "shows the main menu when no name is given" {
            Send-Keys Enter

            Show-Menu | Should -Be "ran A"
        }

        It "goes from the first item round to the last and back" {
            Send-Keys UpArrow, Enter
            Show-Menu -MenuName Main | Should -Be "ran C"

            Send-Keys End, DownArrow, Enter
            Show-Menu -MenuName Main | Should -Be "ran A"
        }

        It "gives back results like 0 and false" {
            New-MenuItem -Name Zero -MenuName Main -DisableConfirm -Action { 0 } | Out-Null
            New-MenuItem -Name No -MenuName Main -DisableConfirm -Action { $false } | Out-Null

            Send-Keys End, UpArrow, Enter
            Show-Menu -MenuName Main | Should -Be 0

            Send-Keys End, Enter
            Show-Menu -MenuName Main | Should -Be $false
        }

        It "hands the menu item to an action that has a param block" {
            New-MenuItem -Name WithParam -MenuName Main -DisableConfirm -Action { param($item) $item.Name } | Out-Null
            Send-Keys End, Enter

            Show-Menu -MenuName Main | Should -Be "WithParam"
        }

        It "runs an item once with -InvokeItem and draws nothing" {
            Show-Menu -MenuName Main -InvokeItem 2 | Should -Be "ran C"

            $script:ran | Should -Be @("C")
            Should -Invoke Read-MenuKey -ModuleName CliScrollMenu -Times 0 -Exactly
        }

        It "gives an error for a menu that does not exist" {
            Show-Menu -MenuName Mian -ErrorVariable err -ErrorAction SilentlyContinue

            $err.Count | Should -BeGreaterThan 0
            Should -Invoke Read-MenuKey -ModuleName CliScrollMenu -Times 0 -Exactly
        }

        It "gives back the same thing as the Go Back item when escape is pressed" {
            Send-Keys Escape

            (Show-Menu -MenuName Main).menu | Should -Be "back"
            $script:ran.Count | Should -Be 0
        }

        It "shows the cursor again when it is done" {
            Send-Keys Enter
            Show-Menu -MenuName Main | Out-Null

            $script:screens[-1] | Should -Be "$([char]27)[?25h"
        }

        It "shows the cursor again when it gets interrupted" {
            # no keys queued so reading one blows up, same as ctrl+c would
            { Show-Menu -MenuName Main } | Should -Throw

            $script:screens[-1] | Should -Be "$([char]27)[?25h"
        }

        It "passes an error from the action on to the caller" {
            New-MenuItem -Name Broken -MenuName Main -DisableConfirm -Action { throw "it broke" } | Out-Null
            Send-Keys End, Enter

            { Show-Menu -MenuName Main } | Should -Throw "*it broke*"
        }
    }

    Context "Items that ask for confirmation" {
        BeforeEach {
            Add-TestItem -Menu Main -Name Careful -Confirm
        }

        It "does not run the item when the answer is not y" {
            Mock -ModuleName CliScrollMenu Read-Host { "n" }
            Send-Keys Enter

            Show-Menu -MenuName Main | Should -BeNullOrEmpty
            $script:ran.Count | Should -Be 0
        }

        It "runs the item when the answer is y" {
            Mock -ModuleName CliScrollMenu Read-Host { "y" }
            Send-Keys Enter

            Show-Menu -MenuName Main | Should -Be "ran Careful"
        }

        It "does not ask when -Force is used" {
            Mock -ModuleName CliScrollMenu Read-Host { "n" }
            Send-Keys Enter

            Show-Menu -MenuName Main -Force | Should -Be "ran Careful"
            Should -Invoke Read-Host -ModuleName CliScrollMenu -Times 0 -Exactly
        }

        It "asks with -InvokeItem too" {
            Mock -ModuleName CliScrollMenu Read-Host { "n" }

            Show-Menu -MenuName Main -InvokeItem 0 | Should -BeNullOrEmpty
            Should -Invoke Read-Host -ModuleName CliScrollMenu -Times 1 -Exactly
        }

        It "asks in multi select too" {
            Mock -ModuleName CliScrollMenu Read-Host { "n" }
            Send-Keys Spacebar, Enter

            Show-Menu -MenuName Main -Multi | Should -BeNullOrEmpty
            Should -Invoke Read-Host -ModuleName CliScrollMenu -Times 1 -Exactly
        }
    }

    Context "Multi select" {
        BeforeEach {
            Add-TestItem -Menu Main -Name A
            Add-TestItem -Menu Main -Name B
            Add-TestItem -Menu Main -Name C
            Add-TestItem -Menu Main -Name Cancel -DisableMultiSelect
        }

        It "runs every ticked item, in the order they are in the menu" {
            # tick C, go back up and tick A
            Send-Keys DownArrow, DownArrow, Spacebar, UpArrow, UpArrow, Spacebar, Enter

            Show-Menu -MenuName Main -Multi | Should -Be @("ran A", "ran C")
        }

        It "unticks an item when space is pressed on it again" {
            Send-Keys Spacebar, Spacebar, DownArrow, Spacebar, Enter

            Show-Menu -MenuName Main -Multi | Should -Be "ran B"
        }

        It "runs the item under the cursor when nothing is ticked" {
            Send-Keys DownArrow, Enter

            Show-Menu -MenuName Main -Multi | Should -Be "ran B"
        }

        It "does not tick an item that has DisableMultiSelect" {
            # space on Cancel should do nothing, so enter back on A only runs A
            Send-Keys End, Spacebar, Home, Enter

            Show-Menu -MenuName Main -Multi | Should -Be "ran A"
        }

        It "runs only the DisableMultiSelect item when enter is pressed on it" {
            Send-Keys Spacebar, End, Enter

            Show-Menu -MenuName Main -Multi | Should -Be "ran Cancel"
        }

        It "ignores space when -Multi is not used" {
            Send-Keys Spacebar, DownArrow, Enter

            Show-Menu -MenuName Main | Should -Be "ran B"
        }

        It "forgets the ticks when the menu closes" {
            Send-Keys Spacebar, Escape
            Show-Menu -MenuName Main -Multi | Out-Null

            Send-Keys DownArrow, Enter
            Show-Menu -MenuName Main -Multi | Should -Be "ran B"
        }

        It "shows which items are ticked, also on the row the cursor is on" {
            Send-Keys Spacebar, Escape
            Show-Menu -MenuName Main -Multi | Out-Null

            $rows = Get-ScreenRows -Screen @(Get-Frames)[-1]
            ($rows -join "`n") | Should -Match ">> \[x\] 1\. Item A <<"
        }
    }

    Context "Show-SubMenu" {
        BeforeEach {
            Add-TestItem -Menu Main -Name A
            Add-TestItem -Menu Main -Name B
            Add-BuiltInMenuItem -MenuName Main -Item Exit
        }

        It "gives an error for a menu that does not exist instead of hanging" {
            Show-SubMenu -MenuName Mian -ErrorVariable err -ErrorAction SilentlyContinue

            $err.Count | Should -BeGreaterThan 0
        }

        It "keeps showing the menu until exit is picked" {
            Send-Keys Enter, DownArrow, Enter, DownArrow, Enter
            Show-SubMenu -MenuName Main

            $script:ran | Should -Be @("A", "B")
            $script:keys.Count | Should -Be 0
        }

        It "comes back to the script when exit is picked" {
            Send-Keys End, Enter
            Show-SubMenu -MenuName Main

            # getting this far is the test. If Exit ended the session the test run would be gone too
            $script:ran.Count | Should -Be 0
        }

        It "leaves the cursor on the item that was just run" {
            Send-Keys DownArrow, Enter, Enter, Escape
            Show-SubMenu -MenuName Main

            $script:ran | Should -Be @("B", "B")
        }

        It "shows what the last action returned under the menu" {
            Send-Keys Enter, Escape
            Show-SubMenu -MenuName Main

            (Get-ScreenRows -Screen @(Get-Frames)[-1])[-1] | Should -Be "DONE=>[ran A]"
        }

        It "shows the error and carries on when an action throws" {
            New-MenuItem -Name Broken -MenuName Main -DisableConfirm -Action { throw "it broke" } | Out-Null
            Send-Keys End, Enter, Home, Enter, Escape
            Show-SubMenu -MenuName Main

            # frame 0 is the menu, 1 is after End, 2 is the first one after the action went wrong
            (Get-ScreenRows -Screen @(Get-Frames)[2])[-1] | Should -Be "ERROR=>[it broke]"
            $script:ran | Should -Be @("A")
        }

        It "leaves on escape" {
            Send-Keys Escape
            Show-SubMenu -MenuName Main

            $script:ran.Count | Should -Be 0
        }

        It "does not get stuck in a menu with no items" {
            New-Menu -Name Empty | Out-Null
            Send-Keys UpArrow, Enter, DownArrow, Spacebar, Enter, Escape
            Show-SubMenu -MenuName Empty

            ((Get-ScreenRows -Screen @(Get-Frames)[0]) -join "`n") | Should -Match "No items in this menu"
            $script:keys.Count | Should -Be 0
        }

        It "does not return anything" {
            Send-Keys Enter, Escape

            Show-SubMenu -MenuName Main | Should -BeNullOrEmpty
        }
    }

    Context "Moving between menus" {
        BeforeEach {
            # Main -> Sub -> SubSub. One action keeps what Show-SubMenu returns and the other
            # lets it through, going back has to work the same for both
            New-Menu -Name Sub -DisplayName "Sub Menu" | Out-Null
            New-Menu -Name SubSub -DisplayName "Sub Sub Menu" | Out-Null

            New-MenuItem -Name OpenSub -MenuName Main -DisableConfirm -Action { $result = Show-SubMenu -MenuName Sub } | Out-Null
            Add-BuiltInMenuItem -MenuName Main -Item Exit

            New-MenuItem -Name OpenSubSub -MenuName Sub -DisableConfirm -Action { Show-SubMenu -MenuName SubSub } | Out-Null
            Add-BuiltInMenuItem -MenuName Sub -Item GoToParent
            Add-BuiltInMenuItem -MenuName Sub -Item Exit

            Add-BuiltInMenuItem -MenuName SubSub -Item GoToParent
            Add-BuiltInMenuItem -MenuName SubSub -Item GoToMainMenu
            Add-BuiltInMenuItem -MenuName SubSub -Item Exit
        }

        It "goes back one menu with Go Back" {
            # into Sub, into SubSub, Go Back, then escape out of Sub and Main
            Send-Keys Enter, Enter, Enter, Escape, Escape
            Show-SubMenu -MenuName Main

            Get-VisitedMenus | Should -Be @("Main Menu", "Sub Menu", "Sub Sub Menu", "Sub Menu", "Main Menu")
        }

        It "goes back one menu with escape" {
            Send-Keys Enter, Escape, Escape
            Show-SubMenu -MenuName Main

            Get-VisitedMenus | Should -Be @("Main Menu", "Sub Menu", "Main Menu")
        }

        It "goes straight back to the main menu with Go to Main Menu" {
            Send-Keys Enter, Enter, DownArrow, Enter, Escape
            Show-SubMenu -MenuName Main

            Get-VisitedMenus | Should -Be @("Main Menu", "Sub Menu", "Sub Sub Menu", "Main Menu")
            $script:keys.Count | Should -Be 0
        }

        It "closes every menu with Exit" {
            Send-Keys Enter, Enter, End, Enter
            Show-SubMenu -MenuName Main

            Get-VisitedMenus | Should -Be @("Main Menu", "Sub Menu", "Sub Sub Menu")
            $script:keys.Count | Should -Be 0
        }

        It "works again after Exit was used" {
            Send-Keys Enter, End, Enter
            Show-SubMenu -MenuName Main

            # if the exit was still hanging around this would close Main straight after Sub
            Send-Keys Enter, Escape, End, Enter
            Show-SubMenu -MenuName Main

            $script:keys.Count | Should -Be 0
            @(Get-VisitedMenus)[-1] | Should -Be "Main Menu"
        }
    }

    Context "Show-ListMenu" {
        BeforeEach {
            $script:items = @(
                [pscustomobject]@{ DisplayName = "Option 1"; Value = 1 },
                [pscustomobject]@{ DisplayName = "Option 2"; Value = 2 },
                [pscustomobject]@{ DisplayName = "Zero"; Value = 0 },
                [pscustomobject]@{ DisplayName = "Pair"; Value = @("a", "b") },
                [pscustomobject]@{ DisplayName = "Cancel"; Value = $null; DisableMultiSelect = $true }
            )
        }

        It "gives back the Value of the picked item" {
            Send-Keys DownArrow, Enter

            Show-ListMenu -MenuItems $script:items | Should -Be 2
        }

        It "gives back a Value of 0" {
            Send-Keys DownArrow, DownArrow, Enter

            Show-ListMenu -MenuItems $script:items | Should -Be 0
        }

        It "gives back nothing for a Value of null" {
            Send-Keys End, Enter

            @(Show-ListMenu -MenuItems $script:items).Count | Should -Be 0
        }

        It "gives back nothing on escape" {
            Send-Keys DownArrow, Escape

            @(Show-ListMenu -MenuItems $script:items).Count | Should -Be 0
        }

        It "gives back every ticked Value with -Multi" {
            Send-Keys Spacebar, DownArrow, Spacebar, Enter

            Show-ListMenu -MenuItems $script:items -Multi | Should -Be @(1, 2)
        }

        It "keeps a Value that is an array in one piece" {
            Send-Keys Spacebar, DownArrow, DownArrow, DownArrow, Spacebar, Enter
            $picked = @(Show-ListMenu -MenuItems $script:items -Multi)

            $picked.Count | Should -Be 2
            $picked[1].Count | Should -Be 2
            $picked[1][1] | Should -Be "b"
        }

        It "takes a list of plain strings" {
            Send-Keys DownArrow, Enter

            Show-ListMenu -MenuItems "red", "green", "blue" | Should -Be "green"
        }

        It "gives back the object itself when it has no Value" {
            $files = @(
                [pscustomobject]@{ Name = "a.txt"; Size = 1 },
                [pscustomobject]@{ Name = "b.txt"; Size = 2 }
            )
            Send-Keys DownArrow, Enter

            (Show-ListMenu -MenuItems $files).Size | Should -Be 2
        }

        It "uses the menu name as the title" {
            Send-Keys Escape
            Show-ListMenu -MenuItems $script:items -MenuName "Pick one"

            Get-VisitedMenus | Should -Be "Pick one"
        }

        It "shows the last result under the menu" {
            Send-Keys Escape
            Show-ListMenu -MenuItems $script:items -LastResult "This folder is empty"

            (Get-ScreenRows -Screen @(Get-Frames)[0])[-1] | Should -Be "DONE=>[This folder is empty]"
        }

        It "does not add a menu, even when a menu with that name is already there" {
            Send-Keys Enter

            Show-ListMenu -MenuItems $script:items -MenuName Main | Should -Be 1
            @(Get-Menu).Count | Should -Be 1
            @(Get-MenuItem -MenuName Main).Count | Should -Be 0
        }

        It "can be left with escape when the list is empty" {
            Send-Keys Enter, Escape

            Show-ListMenu -MenuItems @() | Should -BeNullOrEmpty
        }

        It "is quick with a few thousand items" {
            $many = foreach ($number in 1..4000) { [pscustomobject]@{ DisplayName = "Item $number"; Value = $number } }
            Send-Keys End, Enter

            $time = Measure-Command { $script:picked = Show-ListMenu -MenuItems $many }

            $script:picked | Should -Be 4000
            # should be well under a second, the limit is only there to catch it getting slow
            $time.TotalSeconds | Should -BeLessThan 3
        }
    }
}
