# Tests for the code that works out what a menu looks like. None of it writes to the
# console, it all returns text, so the private functions are called straight from the
# module with InModuleScope.

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"
    Import-Module $script:manifest -Force
}

Describe "Get-MenuLine" {
    It "fills an item row up to the border" {
        InModuleScope CliScrollMenu {
            $line = Get-MenuLine -Text "abc" -Width 20 -IsMenuItem $true

            $line.Text | Should -Be (" abc" + " " * 14)
        }
    }

    It "puts other rows in the middle" {
        InModuleScope CliScrollMenu {
            $line = Get-MenuLine -Text "abcd" -Width 20

            $line.Text | Should -Be (" " * 7 + "abcd" + " " * 7)
        }
    }

    It "cuts text that is too wide instead of breaking the frame" {
        InModuleScope CliScrollMenu {
            $item = Get-MenuLine -Text ("x" * 200) -Width 20 -IsMenuItem $true
            $heading = Get-MenuLine -Text ("y" * 200) -Width 20

            $item.Text | Should -Be (" " + "x" * 14 + "...")
            $heading.Text | Should -Be ("y" * 15 + "...")
        }
    }

    It "keeps the colour it was given" {
        InModuleScope CliScrollMenu {
            (Get-MenuLine -Text "abc" -Width 20 -Color DarkGreen).Color | Should -Be "DarkGreen"
        }
    }
}

Describe "Get-ScrollOffset" {
    It "stays at the top when everything fits" {
        InModuleScope CliScrollMenu {
            Get-ScrollOffset -SelectedIndex 4 -ScrollOffset 3 -ItemCount 10 -Rows 10 | Should -Be 0
        }
    }

    It "does not move while the selected item is still on screen" {
        InModuleScope CliScrollMenu {
            Get-ScrollOffset -SelectedIndex 5 -ScrollOffset 2 -ItemCount 30 -Rows 10 | Should -Be 2
        }
    }

    It "scrolls down one when the selection goes under the last item row" {
        InModuleScope CliScrollMenu {
            # 10 rows is 9 items and the "more items" row, so item 9 is the first one off screen
            Get-ScrollOffset -SelectedIndex 9 -ScrollOffset 0 -ItemCount 30 -Rows 10 | Should -Be 1
        }
    }

    It "scrolls up when the selection goes above the first row" {
        InModuleScope CliScrollMenu {
            Get-ScrollOffset -SelectedIndex 3 -ScrollOffset 8 -ItemCount 30 -Rows 10 | Should -Be 3
        }
    }

    It "shows the end of the list when the selection wraps round to the last item" {
        InModuleScope CliScrollMenu {
            Get-ScrollOffset -SelectedIndex 29 -ScrollOffset 0 -ItemCount 30 -Rows 10 | Should -Be 20
        }
    }
}

Describe "Footer" {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    AfterEach {
        $global:Display = @{}
    }

    It "is one empty row when there is nothing to show" {
        InModuleScope CliScrollMenu {
            $lines = @(Get-FooterLines -Width 76 -MaxLines 5)

            $lines.Count | Should -Be 1
            $lines[0] | Should -Be ""
        }
    }

    It "shows a value from the Display hashtable" {
        $global:Display = @{ Selected = "file.txt" }

        InModuleScope CliScrollMenu {
            Get-FooterLines -Width 76 -MaxLines 5 | Should -Be "| Selected: file.txt |"
        }
    }

    It "puts the values next to each other in name order" {
        $global:Display = @{ Beta = "2"; Alpha = "1"; Gamma = "3" }

        InModuleScope CliScrollMenu {
            Get-FooterLines -Width 76 -MaxLines 5 | Should -Be "| Alpha: 1 | Beta: 2 | Gamma: 3 |"
        }
    }

    It "keeps the order of an ordered hashtable" {
        $global:Display = [ordered]@{ Beta = "2"; Alpha = "1" }

        InModuleScope CliScrollMenu {
            Get-FooterLines -Width 76 -MaxLines 5 | Should -Be "| Beta: 2 | Alpha: 1 |"
        }
    }

    It "wraps a long value over more rows without losing any of it" {
        $path = "C:\" + ("folder\" * 20) + "final-file-name.txt"
        $global:Display = @{ Selected = $path }

        InModuleScope CliScrollMenu -Parameters @{ path = $path } {
            $lines = @(Get-FooterLines -Width 76 -MaxLines 10)

            $lines.Count | Should -BeGreaterThan 1
            $lines | ForEach-Object { $_.Length | Should -BeLessOrEqual 76 }
            # take the "| " and " |" off each row and glue them back together
            $joined = ($lines | ForEach-Object { $_.Substring(2, $_.Length - 4) }) -join ""
            $joined | Should -Be "Selected: $path"
        }
    }

    It "starts a new row when the next value does not fit" {
        $global:Display = @{ A = "a" * 66; B = "bb" }

        InModuleScope CliScrollMenu {
            $lines = @(Get-FooterLines -Width 76 -MaxLines 5)

            $lines[0] | Should -Be ("| A: " + "a" * 66 + " |")
            $lines[1] | Should -Be "| B: bb |"
        }
    }

    It "does not split a value that has a | in it" {
        $global:Display = @{ Command = "dir | sort" }

        InModuleScope CliScrollMenu {
            Get-FooterLines -Width 76 -MaxLines 5 | Should -Be "| Command: dir | sort |"
        }
    }

    It "stops at MaxLines and shows there was more" {
        $global:Display = @{ Selected = "x" * 500 }

        InModuleScope CliScrollMenu {
            $lines = @(Get-FooterLines -Width 76 -MaxLines 2)

            $lines.Count | Should -Be 2
            $lines[1] | Should -BeLike "*... |"
            $lines[1].Length | Should -BeLessOrEqual 76
        }
    }

    It "shows FooterText above the values" {
        Set-MenuOption -FooterText "Running as me"
        $global:Display = @{ A = "1" }

        InModuleScope CliScrollMenu {
            Get-FooterLines -Width 76 -MaxLines 5 | Should -Be @("Running as me", "| A: 1 |")
        }
    }
}

Describe "Get-MenuFrame" {
    BeforeEach {
        Import-Module $script:manifest -Force
        Set-MenuOption -Heading "My Tool" -SubHeading "v1"
        New-Menu -Name Main -DisplayName "Main Menu" | Out-Null
        foreach ($number in 1..30)
        {
            New-MenuItem -Name "Item$number" -DisplayName "Item $number" -MenuName Main -DisableConfirm | Out-Null
        }
        New-Menu -Name Empty | Out-Null
    }

    AfterEach {
        $global:Display = @{}
    }

    It "uses every row it is given and makes them all the same width" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Main) -Width 80 -Height 20

            $frame.Lines.Count | Should -Be 20
            $frame.Lines | ForEach-Object { $_.Text.Length | Should -Be 78 }
        }
    }

    It "has the menu name, heading and sub heading at the top" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Main) -Width 80 -Height 20

            $frame.Lines[0].Text | Should -Be ("*" * 78)
            $frame.Lines[1].Text.Trim() | Should -Be "Main Menu"
            $frame.Lines[2].Text.Trim() | Should -Be "My Tool"
            $frame.Lines[3].Text.Trim() | Should -Be "v1"
            $frame.Lines[4].Text | Should -Be ("*" * 78)
        }
    }

    It "uses the menu name when there is no display name" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Empty) -Width 80 -Height 20

            $frame.Lines[1].Text.Trim() | Should -Be "Empty"
        }
    }

    It "marks the selected item" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Main) -SelectedIndex 2 -Width 80 -Height 20
            $selected = @($frame.Lines | Where-Object { $_.Text -like "*>>*" })

            $selected.Count | Should -Be 1
            $selected[0].Text.TrimEnd() | Should -Be " >> 3. Item 3 <<"
            $selected[0].Color | Should -Be "DarkGreen"
        }
    }

    It "says how many items there are below the last one shown" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Main) -Width 80 -Height 20
            $text = $frame.Lines.Text -join "`n"

            $frame.ItemRows | Should -Be 10
            $text | Should -Match "9\. Item 9"
            $text | Should -Not -Match "10\. Item 10"
            $text | Should -Match "\[and 21 more items\]"
        }
    }

    It "shows the last items without a more items row at the end of the list" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Main) -SelectedIndex 29 -Width 80 -Height 20
            $text = $frame.Lines.Text -join "`n"

            $frame.ScrollOffset | Should -Be 20
            $text | Should -Match "21\. Item 21"
            $text | Should -Match ">> 30\. Item 30 <<"
            $text | Should -Not -Match "more items"
        }
    }

    It "always has the selected item on screen while moving through the list" {
        InModuleScope CliScrollMenu {
            $menu = Find-Menu -Name Main
            foreach ($height in 14, 20)
            {
                $offset = 0
                # all the way down and then all the way back up
                foreach ($index in (0..29) + (28..0))
                {
                    $frame = Get-MenuFrame -Menu $menu -SelectedIndex $index -ScrollOffset $offset -Width 80 -Height $height
                    $offset = $frame.ScrollOffset
                    $selected = @($frame.Lines | Where-Object { $_.Text -like "*>> $($index + 1). *" })

                    $selected.Count | Should -Be 1 -Because "item $($index + 1) is selected at height $height"
                    $frame.Lines.Count | Should -Be $height
                    ($frame.Lines.Text -join "`n") | Should -Not -Match "and 1 more items"
                }
            }
        }
    }

    It "cuts a long item name but keeps the selection marker" {
        New-MenuItem -Name Long -DisplayName ("long name " * 30) -MenuName Empty | Out-Null

        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Empty) -Width 40 -Height 20
            $selected = $frame.Lines | Where-Object { $_.Text -like "*>>*" }

            $selected.Text.Length | Should -Be 38
            $selected.Text.TrimEnd() | Should -BeLike " >> 1. long name*... <<"
        }
    }

    It "says so when the menu has no items" {
        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Empty) -Width 80 -Height 20

            $frame.Lines.Count | Should -Be 20
            ($frame.Lines.Text -join "`n") | Should -Match "\[No items in this menu\]"
        }
    }

    It "shows tick boxes in multi select" {
        New-MenuItem -Name One -DisplayName "One" -MenuName Empty | Out-Null
        New-MenuItem -Name Two -DisplayName "Two" -MenuName Empty | Out-Null
        New-MenuItem -Name Cancel -DisplayName "Cancel" -MenuName Empty -DisableMultiSelect | Out-Null

        InModuleScope CliScrollMenu {
            $frame = Get-MenuFrame -Menu (Find-Menu -Name Empty) -SelectedIndex 1 -Checked @(1) -Multi -Width 80 -Height 20
            $rows = $frame.Lines.Text | ForEach-Object { $_.TrimEnd() }

            $rows | Should -Contain "    [ ] 1. One"
            $rows | Should -Contain " >> [x] 2. Two <<"
            $rows | Should -Contain "        3. Cancel"
        }
    }

    It "fits in a small window by dropping the bits around the items" {
        InModuleScope CliScrollMenu {
            $menu = Find-Menu -Name Main
            foreach ($height in 6..12)
            {
                $frame = Get-MenuFrame -Menu $menu -Width 80 -Height $height

                $frame.Lines.Count | Should -Be $height
                @($frame.Lines | Where-Object { $_.Text -like "*>>*" }).Count | Should -Be 1
            }
        }
    }

    It "does not let a big footer push the items off the screen" {
        $global:Display = @{}
        foreach ($number in 1..6)
        {
            $global:Display["Key$number"] = "value " * 12
        }

        InModuleScope CliScrollMenu {
            $menu = Find-Menu -Name Main
            foreach ($height in 10..20)
            {
                $frame = Get-MenuFrame -Menu $menu -Width 80 -Height $height

                $frame.Lines.Count | Should -Be $height
                @($frame.Lines | Where-Object { $_.Text -like "*>>*" }).Count | Should -Be 1
            }
        }
    }
}

Describe "ConvertTo-MenuScreen" {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    It "is one string that starts at the top left with the cursor hidden" {
        InModuleScope CliScrollMenu {
            $esc = [char]27
            $lines = @((Get-MenuLine -Text "one" -Width 20), (Get-MenuLine -Text "two" -Width 20))
            $screen = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 20

            $screen | Should -BeOfType [string]
            $screen.StartsWith("$esc[?25l$esc[H") | Should -BeTrue
        }
    }

    It "has a bordered row for every line, then the hint and the status" {
        InModuleScope CliScrollMenu {
            $lines = @((Get-MenuLine -Text "one" -Width 20), (Get-MenuLine -Text "two" -Width 20))
            $screen = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 20
            $rows = ($screen -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "") -split "`r`n"

            $rows.Count | Should -Be 4
            $rows[0] | Should -Be "*       one        *"
            $rows[1] | Should -Be "*       two        *"
            $rows[2] | Should -Be "the hint"
            $rows[3] | Should -Be "the status"
        }
    }

    It "leaves the cursor on the row under the status" {
        InModuleScope CliScrollMenu {
            $lines = @((Get-MenuLine -Text "one" -Width 20), (Get-MenuLine -Text "two" -Width 20))
            $screen = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 20

            $screen.EndsWith("$([char]27)[5;1H") | Should -BeTrue
        }
    }

    It "shows the cursor where it is told to leave it" {
        InModuleScope CliScrollMenu {
            $esc = [char]27
            $lines = @((Get-MenuLine -Text "one" -Width 20), (Get-MenuLine -Text "two" -Width 20))
            $screen = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 20 -CursorRow 8 -CursorColumn 5

            $screen.StartsWith("$esc[?25l$esc[H") | Should -BeTrue
            $screen.EndsWith("$esc[8;5H$esc[?25h") | Should -BeTrue
            $screen.Contains("$esc[5;1H") | Should -BeFalse
        }
    }

    It "only clears to the end of a row when the menu is narrower than the window" {
        InModuleScope CliScrollMenu {
            $clear = "$([char]27)[K"
            $lines = @((Get-MenuLine -Text "one" -Width 20), (Get-MenuLine -Text "two" -Width 20))
            $full = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 20
            $narrow = ConvertTo-MenuScreen -Lines $lines -Hint "the hint" -Status "the status" -Width 20 -WindowWidth 30

            # at full width the cursor is sat on the last column and clearing from there rubs out the border
            ($full -split "`r`n")[0].Contains($clear) | Should -BeFalse
            ($narrow -split "`r`n")[0].Contains($clear) | Should -BeTrue
        }
    }

    It "cuts the hint and the status when they are wider than the menu" {
        InModuleScope CliScrollMenu {
            $lines = @((Get-MenuLine -Text "one" -Width 20))
            $screen = ConvertTo-MenuScreen -Lines $lines -Hint ("h" * 100) -Status ("s" * 100) -Width 20 -WindowWidth 20
            $rows = ($screen -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "") -split "`r`n"

            $rows[1] | Should -Be ("h" * 16 + "...")
            $rows[2] | Should -Be ("s" * 16 + "...")
        }
    }

    It "clears what is under the menu only when asked to" {
        InModuleScope CliScrollMenu {
            $clear = "$([char]27)[J"
            $lines = @((Get-MenuLine -Text "one" -Width 20))

            (ConvertTo-MenuScreen -Lines $lines -Width 20 -WindowWidth 20).Contains($clear) | Should -BeFalse
            (ConvertTo-MenuScreen -Lines $lines -Width 20 -WindowWidth 20 -ClearBelow).Contains($clear) | Should -BeTrue
        }
    }

    It "uses the colours from the options" {
        Set-MenuOption -MenuFillChar "#" -MenuFillColor DarkYellow

        InModuleScope CliScrollMenu {
            $esc = [char]27
            $lines = @((Get-MenuLine -Text "one" -Width 20 -Color DarkGreen))
            $screen = ConvertTo-MenuScreen -Lines $lines -Width 20 -WindowWidth 20

            ($screen -split "`r`n")[0] | Should -BeLike "*$esc``[33m#$esc``[32m       one        $esc``[33m#*"
        }
    }
}

Describe "Get-TerminalFrame" {
    BeforeEach {
        Import-Module $script:manifest -Force
        Set-MenuOption -Heading "My Tool" -SubHeading "v1"
    }

    It "puts the rows of the screen where the items go" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $rows = (Get-FrameLayout -Width 80 -Height 20).ItemRows
            $screen = New-Object CliScrollMenu.TerminalScreen 76, $rows, 100
            $screen.Feed("hello")

            $frame = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20
            $first = $frame.Lines[$frame.BodyRow].Text -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", ""

            $frame.Lines.Count | Should -Be 20
            $frame.ItemRows | Should -Be $rows
            $frame.Lines[1].Text.Trim() | Should -Be "ping"
            $first | Should -Be (" hello" + " " * 72)
        }
    }

    It "makes every row of the screen as wide as the frame" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $rows = (Get-FrameLayout -Width 80 -Height 20).ItemRows
            $screen = New-Object CliScrollMenu.TerminalScreen 76, $rows, 100
            $screen.Feed("one`r`n$([char]27)[31mtwo$([char]27)[0m`r`n" + "x" * 200)

            $frame = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20
            $body = $frame.Lines[$frame.BodyRow..($frame.BodyRow + $frame.ItemRows - 1)]

            $body.Count | Should -Be $rows
            $body | ForEach-Object { ($_.Text -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "").Length | Should -Be 78 }
        }
    }

    It "shows the history when the top is before the screen" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $rows = (Get-FrameLayout -Width 80 -Height 20).ItemRows
            $screen = New-Object CliScrollMenu.TerminalScreen 76, $rows, 100
            $screen.Feed((1..($rows + 3) | ForEach-Object { "line $_" }) -join "`r`n")
            $screen.HistoryCount | Should -Be 3

            $old = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20
            $now = Get-TerminalFrame -Title "ping" -Screen $screen -Top 3 -Width 80 -Height 20

            $old.Lines[$old.BodyRow].Text | Should -BeLike "*line 1 *"
            $now.Lines[$now.BodyRow].Text | Should -BeLike "*line 4 *"
            $now.Lines[$now.BodyRow + $rows - 1].Text | Should -BeLike "*line $($rows + 3) *"
        }
    }

    It "keeps the colours of the command" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $esc = [char]27
            $screen = New-Object CliScrollMenu.TerminalScreen 76, 5, 100
            $screen.Feed("$esc[31mred")

            $frame = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20
            $text = $frame.Lines[$frame.BodyRow].Text

            $text.Contains("$esc[31mred") | Should -BeTrue
            # all of it is switched off again before the border
            $text.EndsWith("$esc[0m ") | Should -BeTrue
        }
    }

    It "draws text the command gave no colour like a menu item" {
        Set-MenuOption -MenuItemColor Green

        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $esc = [char]27
            $screen = New-Object CliScrollMenu.TerminalScreen 76, 5, 100
            $screen.Feed("plain")

            $frame = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20

            $frame.Lines[$frame.BodyRow].Text.Contains("$esc[92mplain") | Should -BeTrue
        }
    }

    It "says which row of the frame the screen starts on" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $screen = New-Object CliScrollMenu.TerminalScreen 76, 11, 100
            $screen.Feed("here")

            $big = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 20
            # no room for the heading or the empty rows in this one
            $small = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -Width 80 -Height 7

            $big.BodyRow | Should -Be 6
            $big.Lines[6].Text | Should -BeLike "*here*"
            $small.BodyRow | Should -Be 3
            $small.Lines[3].Text | Should -BeLike "*here*"
            $small.Lines.Count | Should -Be 7
        }
    }

    It "shows the empty text when it gets one" {
        InModuleScope CliScrollMenu {
            Initialize-MenuTerminal | Should -BeTrue
            $screen = New-Object CliScrollMenu.TerminalScreen 76, 11, 100

            $frame = Get-TerminalFrame -Title "ping" -Screen $screen -Top 0 -EmptyText "[No output]" -Width 80 -Height 20

            $frame.Lines.Count | Should -Be 20
            $frame.Lines[$frame.BodyRow].Text | Should -Be (" [No output]".PadRight(78))
            $frame.Lines[$frame.BodyRow].Color | Should -Be "DarkYellow"
        }
    }
}

Describe "Format-MenuResult" {
    It "is empty when there is no result" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result $null | Should -Be ""
            Format-MenuResult -Result "" | Should -Be ""
            Format-MenuResult -Result @() | Should -Be ""
        }
    }

    It "shows the result" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result "Hello, world!" | Should -Be "DONE=>[Hello, world!]"
        }
    }

    It "shows results like 0 and false" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result 0 | Should -Be "DONE=>[0]"
            Format-MenuResult -Result $false | Should -Be "DONE=>[False]"
        }
    }

    It "puts a list on one row" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result @("a", "b", "c") | Should -Be "DONE=>[a, b, c]"
        }
    }

    It "puts text with line breaks on one row" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result "first`r`nsecond`n  third" | Should -Be "DONE=>[first second third]"
        }
    }

    It "shows an object even if it has a property with menu in the name" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result ([pscustomobject]@{ MenuName = "Main" }) | Should -Be "DONE=>[@{MenuName=Main}]"
        }
    }

    It "is empty for a go back, main or exit result" {
        InModuleScope CliScrollMenu {
            Format-MenuResult -Result ([pscustomobject]@{ menu = "back" }) | Should -Be ""
        }
    }

    It "shows the message of an error" {
        InModuleScope CliScrollMenu {
            $failed = try { throw "it broke" } catch { $_ }

            Format-MenuResult -Result $failed | Should -Be "ERROR=>[it broke]"
        }
    }
}

Describe "Get-MenuNavigation" {
    It "knows the results of the built in go back, main menu and exit items" {
        InModuleScope CliScrollMenu {
            Get-MenuNavigation -Result ([pscustomobject]@{ menu = "back" }) | Should -Be "back"
            Get-MenuNavigation -Result ([pscustomobject]@{ menu = "main" }) | Should -Be "main"
            Get-MenuNavigation -Result ([pscustomobject]@{ menu = "exit" }) | Should -Be "exit"
        }
    }

    It "leaves every other result alone" {
        InModuleScope CliScrollMenu {
            Get-MenuNavigation -Result $null | Should -BeNullOrEmpty
            Get-MenuNavigation -Result "exit" | Should -BeNullOrEmpty
            Get-MenuNavigation -Result ([pscustomobject]@{ menu = "lunch" }) | Should -BeNullOrEmpty
            Get-MenuNavigation -Result ([pscustomobject]@{ MenuName = "back" }) | Should -BeNullOrEmpty
        }
    }
}

Describe "Write-MenuScreen" {
    BeforeEach {
        Import-Module $script:manifest -Force

        $script:written = New-Object System.Collections.ArrayList
        Mock -ModuleName CliScrollMenu Write-Host {
            $script:written.Add([pscustomobject]@{ Text = $Object; NoNewline = [bool]$NoNewline }) | Out-Null
        }
        Mock -ModuleName CliScrollMenu Clear-Host { }
    }

    It "writes a frame as it is and in one go when the console knows escape codes" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }

        InModuleScope CliScrollMenu {
            Write-MenuScreen -Text "$([char]27)[Hone`r`ntwo"
        }

        $script:written.Count | Should -Be 1
        $script:written[0].Text | Should -Be "$([char]27)[Hone`r`ntwo"
        $script:written[0].NoNewline | Should -BeTrue
        Should -Invoke Clear-Host -ModuleName CliScrollMenu -Times 0 -Exactly
    }

    It "clears the screen and writes plain text when the console does not" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $false }

        InModuleScope CliScrollMenu {
            $esc = [char]27
            Write-MenuScreen -Text "$esc[?25l$esc[H$esc[33mone$esc[K`r`ntwo$esc[J$esc[3;1H"
        }

        $script:written.Count | Should -Be 1
        $script:written[0].Text | Should -Be "one`r`ntwo"
        Should -Invoke Clear-Host -ModuleName CliScrollMenu -Times 1 -Exactly
    }

    It "leaves the screen alone when there is only a cursor code to write and the console would not know it" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $false }

        InModuleScope CliScrollMenu {
            Write-MenuScreen -Text "$([char]27)[?25h"
        }

        $script:written.Count | Should -Be 0
        Should -Invoke Clear-Host -ModuleName CliScrollMenu -Times 0 -Exactly
    }
}

Describe "Get-MenuSize" {
    BeforeEach {
        Import-Module $script:manifest -Force
        Mock -ModuleName CliScrollMenu Get-WindowSize { [pscustomobject]@{ Width = 120; Height = 40 } }
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
    }

    It "stays one column short of the window on a console without escape codes" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $false }
        Set-MenuOption -MaxWidth 0 -MaxHeight 0

        InModuleScope CliScrollMenu {
            (Get-MenuSize).Width | Should -Be 119
        }
    }

    It "is the window size capped by MaxWidth and MaxHeight" {
        Set-MenuOption -MaxWidth 100 -MaxHeight 30

        InModuleScope CliScrollMenu {
            $size = Get-MenuSize

            $size.Width | Should -Be 100
            $size.Height | Should -Be 30
            $size.WindowWidth | Should -Be 120
        }
    }

    It "is never bigger than the window" {
        Set-MenuOption -MaxWidth 200 -MaxHeight 200

        InModuleScope CliScrollMenu {
            $size = Get-MenuSize

            $size.Width | Should -Be 120
            $size.Height | Should -Be 40
        }
    }

    It "is the whole window when the max is 0" {
        Set-MenuOption -MaxWidth 0 -MaxHeight 0

        InModuleScope CliScrollMenu {
            $size = Get-MenuSize

            $size.Width | Should -Be 120
            $size.Height | Should -Be 40
        }
    }
}
