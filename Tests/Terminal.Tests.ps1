# Tests for the terminal a command runs in when Invoke-MenuCommand gives it a keyboard.
# In the first two parts nothing starts a real program or touches a real console: the
# command is a fake that sends what a test tells it to, and so is the keyboard. The last
# part runs real commands, with keys that get pressed when the right thing is on screen.

BeforeDiscovery {
    $e = [string][char]27

    # Char is the character Windows gives for the key (0 when it has none), With is what
    # was held down
    $script:keys = @(
        @{ Name = "a";                    Char = 97;   Key = "A";          With = "";              Sends = "a" }
        @{ Name = "shift+a";              Char = 65;   Key = "A";          With = "Shift";         Sends = "A" }
        @{ Name = "1";                    Char = 49;   Key = "D1";         With = "";              Sends = "1" }
        @{ Name = "space";                Char = 32;   Key = "Spacebar";   With = "";              Sends = " " }
        @{ Name = "a letter with an accent"; Char = 0xE9; Key = "Oem7";    With = "";              Sends = [string][char]0xE9 }
        @{ Name = "enter";                Char = 13;   Key = "Enter";      With = "";              Sends = "`r" }
        @{ Name = "tab";                  Char = 9;    Key = "Tab";        With = "";              Sends = "`t" }
        @{ Name = "escape";               Char = 27;   Key = "Escape";     With = "";              Sends = $e }
        @{ Name = "backspace";            Char = 8;    Key = "Backspace";  With = "";              Sends = [string][char]127 }
        @{ Name = "shift+tab";            Char = 9;    Key = "Tab";        With = "Shift";         Sends = "$e[Z" }
        @{ Name = "ctrl+backspace";       Char = 127;  Key = "Backspace";  With = "Control";       Sends = [string][char]8 }
        @{ Name = "alt+backspace";        Char = 8;    Key = "Backspace";  With = "Alt";           Sends = $e + [char]127 }
        @{ Name = "up";                   Char = 0;    Key = "UpArrow";    With = "";              Sends = "$e[A" }
        @{ Name = "down";                 Char = 0;    Key = "DownArrow";  With = "";              Sends = "$e[B" }
        @{ Name = "right";                Char = 0;    Key = "RightArrow"; With = "";              Sends = "$e[C" }
        @{ Name = "left";                 Char = 0;    Key = "LeftArrow";  With = "";              Sends = "$e[D" }
        @{ Name = "home";                 Char = 0;    Key = "Home";       With = "";              Sends = "$e[H" }
        @{ Name = "end";                  Char = 0;    Key = "End";        With = "";              Sends = "$e[F" }
        @{ Name = "insert";               Char = 0;    Key = "Insert";     With = "";              Sends = "$e[2~" }
        @{ Name = "delete";               Char = 0;    Key = "Delete";     With = "";              Sends = "$e[3~" }
        @{ Name = "page up";              Char = 0;    Key = "PageUp";     With = "";              Sends = "$e[5~" }
        @{ Name = "page down";            Char = 0;    Key = "PageDown";   With = "";              Sends = "$e[6~" }
        @{ Name = "F1";                   Char = 0;    Key = "F1";         With = "";              Sends = "${e}OP" }
        @{ Name = "F2";                   Char = 0;    Key = "F2";         With = "";              Sends = "${e}OQ" }
        @{ Name = "F3";                   Char = 0;    Key = "F3";         With = "";              Sends = "${e}OR" }
        @{ Name = "F4";                   Char = 0;    Key = "F4";         With = "";              Sends = "${e}OS" }
        @{ Name = "F5";                   Char = 0;    Key = "F5";         With = "";              Sends = "$e[15~" }
        @{ Name = "F6";                   Char = 0;    Key = "F6";         With = "";              Sends = "$e[17~" }
        @{ Name = "F7";                   Char = 0;    Key = "F7";         With = "";              Sends = "$e[18~" }
        @{ Name = "F8";                   Char = 0;    Key = "F8";         With = "";              Sends = "$e[19~" }
        @{ Name = "F9";                   Char = 0;    Key = "F9";         With = "";              Sends = "$e[20~" }
        @{ Name = "F10";                  Char = 0;    Key = "F10";        With = "";              Sends = "$e[21~" }
        @{ Name = "F11";                  Char = 0;    Key = "F11";        With = "";              Sends = "$e[23~" }
        @{ Name = "F12";                  Char = 0;    Key = "F12";        With = "";              Sends = "$e[24~" }
        @{ Name = "ctrl+right";           Char = 0;    Key = "RightArrow"; With = "Control";       Sends = "$e[1;5C" }
        @{ Name = "shift+up";             Char = 0;    Key = "UpArrow";    With = "Shift";         Sends = "$e[1;2A" }
        @{ Name = "alt+left";             Char = 0;    Key = "LeftArrow";  With = "Alt";           Sends = "$e[1;3D" }
        @{ Name = "ctrl+shift+end";       Char = 0;    Key = "End";        With = "Control,Shift"; Sends = "$e[1;6F" }
        @{ Name = "ctrl+delete";          Char = 0;    Key = "Delete";     With = "Control";       Sends = "$e[3;5~" }
        @{ Name = "shift+F5";             Char = 0;    Key = "F5";         With = "Shift";         Sends = "$e[15;2~" }
        @{ Name = "ctrl+F1";              Char = 0;    Key = "F1";         With = "Control";       Sends = "$e[1;5P" }
        @{ Name = "ctrl+a";               Char = 1;    Key = "A";          With = "Control";       Sends = [string][char]1 }
        @{ Name = "ctrl+z";               Char = 26;   Key = "Z";          With = "Control";       Sends = [string][char]26 }
        @{ Name = "ctrl+c";               Char = 3;    Key = "C";          With = "Control";       Sends = [string][char]3 }
        @{ Name = "ctrl+space";           Char = 0;    Key = "Spacebar";   With = "Control";       Sends = [string][char]0 }
        @{ Name = "alt+x";                Char = 120;  Key = "X";          With = "Alt";           Sends = "${e}x" }
        @{ Name = "a character that needs AltGr"; Char = 64; Key = "Q";    With = "Control,Alt";   Sends = "@" }
        @{ Name = "a key that has no character"; Char = 0; Key = "VolumeUp"; With = "";            Sends = "" }
    )
}

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"
    Import-Module $script:manifest -Force
    $script:e = [string][char]27

    # A key the way the console hands it over. It is a character or the name of a key,
    # with Shift+, Alt+ or Ctrl+ in front for what is held down: a, Enter, Shift+PageUp
    function New-Key
    {
        Param([string]$Spec)

        $shift = $Spec -match "Shift\+"
        $alt = $Spec -match "Alt\+"
        $control = $Spec -match "Ctrl\+"
        $name = $Spec -replace "^((Shift|Alt|Ctrl)\+)+", ""

        if ($name.Length -eq 1)
        {
            $key = [ConsoleKey]$name.ToUpper()
            $char = [char]$name
            # Windows makes ctrl with a letter a control character
            if ($control) { $char = [char]([int][char]$name.ToUpper() - 64) }
        }
        else
        {
            $key = [ConsoleKey]$name
            $char = [char][int]@{ Enter = 13; Escape = 27; Tab = 9 }[$name]
        }

        New-Object -TypeName System.ConsoleKeyInfo -ArgumentList $char, $key, $shift, $alt, $control
    }

    # What the "user" does, eg Send-Keys a, Enter, Wait, Shift+PageUp. The loop takes all
    # the keys that are there in one round, up to a Wait. A script block is a Wait in which
    # something else happens, the clock moving on for example
    function Send-Keys
    {
        Param([object[]]$Keys)

        foreach ($key in $Keys)
        {
            if ($key -is [scriptblock] -or $key -eq "Wait")
            {
                $script:keys.Enqueue($key)
            }
            else
            {
                $script:keys.Enqueue((New-Key -Spec $key))
            }
        }
    }

    # Keys for a real command. They are pressed once the screen shows something that
    # matches When, so a test does not depend on how fast the command is
    function Send-KeysWhen
    {
        Param([string]$When, [string[]]$Keys)

        foreach ($key in $Keys)
        {
            $script:keys.Enqueue([pscustomobject]@{ When = $When; Key = (New-Key -Spec $key) })
        }
    }

    # What the fake command sends, one piece for every round of the loop. It runs for as
    # many rounds as there are pieces, an empty one is a round in which it sends nothing
    function Add-Output
    {
        Param([string[]]$Pieces)

        foreach ($piece in $Pieces)
        {
            $script:output.Enqueue($piece)
        }
    }

    # the frames that were drawn, without the write that gives the cursor back at the end
    function Get-Frames
    {
        # the comma keeps a single frame from coming back as text and not as a list
        ,@($script:screens | Where-Object { $_ -match "`r`n" })
    }

    # the rows of one frame as plain text
    function Get-ScreenRows
    {
        Param([string]$Screen)

        ($Screen -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "") -split "`r`n"
    }

    # The 10 rows the terminal is drawn in (the window in these tests is 80 by 24), without
    # the border and the space after it
    function Get-TerminalRows
    {
        Param([string]$Screen)

        foreach ($row in (Get-ScreenRows -Screen $Screen)[6..15])
        {
            $row.Substring(1, $row.Length - 2).TrimEnd() -replace '^ ', ''
        }
    }

    # the row under the frame that says what the keys do, and the one under that
    function Get-Hint
    {
        Param([string]$Screen)

        (Get-ScreenRows -Screen $Screen)[20]
    }

    function Get-Status
    {
        Param([string]$Screen)

        (Get-ScreenRows -Screen $Screen)[21]
    }
}

Describe "ConvertTo-TerminalKey" {
    It "knows what <Name> sends" -ForEach $script:keys {
        $info = New-Object -TypeName System.ConsoleKeyInfo -ArgumentList @(
            [char]$Char, [ConsoleKey]$Key, ($With -match "Shift"), ($With -match "Alt"), ($With -match "Control")
        )

        $sent = InModuleScope CliScrollMenu -Parameters @{ Info = $info } { ConvertTo-TerminalKey -Key $Info }

        $sent | Should -BeOfType [string]
        $sent | Should -BeExactly $Sends
    }
}

Describe "Invoke-MenuCommand with a terminal" {
    BeforeAll {
        InModuleScope CliScrollMenu { Initialize-MenuTerminal } | Should -BeTrue
    }

    BeforeEach {
        Import-Module $script:manifest -Force
        $global:Display = @{}

        $script:keys = New-Object System.Collections.Queue
        $script:output = New-Object System.Collections.Queue
        $script:screens = New-Object System.Collections.ArrayList
        $script:started = New-Object System.Collections.ArrayList
        $script:startedOldWay = New-Object System.Collections.ArrayList
        $script:ctrlC = New-Object System.Collections.ArrayList
        # what the command was sent, and how much of it there was each time a frame was drawn
        $script:written = New-Object System.Collections.ArrayList
        $script:writtenWhenDrawn = New-Object System.Collections.ArrayList
        $script:resized = New-Object System.Collections.ArrayList
        $script:killed = 0
        $script:disposed = 0
        $script:exitCode = 0
        $script:screen = $null
        $script:maxHistory = 5000
        $script:window = [pscustomobject]@{ Width = 80; Height = 24 }
        $script:now = Get-Date -Year 2026 -Month 1 -Day 1 -Hour 12 -Minute 0 -Second 0

        # the command. It has ended once it sent everything a test gave it with Add-Output
        $script:console = New-Object -TypeName psobject
        $script:console | Add-Member -MemberType ScriptMethod -Name Read -Value {
            if ($script:output.Count -gt 0) { return [string]$script:output.Dequeue() }
            ""
        }
        $script:console | Add-Member -MemberType ScriptMethod -Name Write -Value {
            Param($text)
            $script:written.Add($text) | Out-Null
        }
        $script:console | Add-Member -MemberType ScriptMethod -Name Resize -Value {
            Param($columns, $rows)
            $script:resized.Add("$columns by $rows") | Out-Null
        }
        $script:console | Add-Member -MemberType ScriptMethod -Name Kill -Value {
            $script:killed++
            $script:output.Clear()
        }
        $script:console | Add-Member -MemberType ScriptMethod -Name Dispose -Value { $script:disposed++ }
        $script:console | Add-Member -MemberType ScriptProperty -Name HasExited -Value { $script:output.Count -eq 0 }
        $script:console | Add-Member -MemberType ScriptProperty -Name OutputEnded -Value { $script:output.Count -eq 0 }
        $script:console | Add-Member -MemberType ScriptProperty -Name ExitCode -Value { $script:exitCode }

        Mock -ModuleName CliScrollMenu Test-MenuTerminalAvailable { $true }
        Mock -ModuleName CliScrollMenu Start-MenuTerminal {
            $script:started.Add("$Command on $Columns by $Rows") | Out-Null
            # the screen is the real one
            $script:screen = New-Object -TypeName CliScrollMenu.TerminalScreen -ArgumentList $Columns, $Rows, $script:maxHistory
            [pscustomobject]@{ Console = $script:console; Screen = $script:screen }
        }
        # the way a command is run without a terminal, it has ended before it sent anything
        Mock -ModuleName CliScrollMenu Start-MenuProcess {
            $script:startedOldWay.Add($Command) | Out-Null
            [pscustomobject]@{ ExitCode = 0 }
        }
        Mock -ModuleName CliScrollMenu Receive-MenuProcessOutput { }
        Mock -ModuleName CliScrollMenu Test-MenuProcessDone { $true }
        Mock -ModuleName CliScrollMenu Stop-MenuProcess { }
        # says ctrl+c was not a key before, like a console normally has it
        Mock -ModuleName CliScrollMenu Set-ControlCAsInput {
            $script:ctrlC.Add($Enabled) | Out-Null
            $false
        }
        Mock -ModuleName CliScrollMenu Test-MenuKeyAvailable {
            # a real screen would sit and wait here forever, fail the test instead
            if ($script:keys.Count -eq 0) { throw "The test ran out of keys" }
            $next = $script:keys.Peek()
            if ($next -is [scriptblock])
            {
                $script:keys.Dequeue() | Out-Null
                & $next
                return $false
            }
            if ("$next" -eq "Wait")
            {
                $script:keys.Dequeue() | Out-Null
                return $false
            }
            $true
        }
        # like the real one: the whole key when that is asked for, else only which key it was
        Mock -ModuleName CliScrollMenu Read-MenuKey {
            $key = $script:keys.Dequeue()
            if ($KeyInfo) { return $key }
            $key.Key
        }
        Mock -ModuleName CliScrollMenu Start-Sleep { }
        Mock -ModuleName CliScrollMenu Get-Date { $script:now }
        Mock -ModuleName CliScrollMenu Write-MenuScreen {
            $script:screens.Add($Text) | Out-Null
            $script:writtenWhenDrawn.Add($script:written.Count) | Out-Null
        }
        Mock -ModuleName CliScrollMenu Get-WindowSize { $script:window }
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
    }

    AfterEach {
        # dont leave a footer behind for the other tests
        $global:Display = @{}
    }

    Context "running" {
        It "starts the command on a terminal as big as the middle of the frame" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "ping localhost"

            $script:started | Should -Be "ping localhost on 76 by 10"
            $script:startedOldWay.Count | Should -Be 0
        }

        It "shows what the command draws where the menu items normally are" {
            Add-Output "hello`r`n$($script:e)[31mworld", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-TerminalRows -Screen (Get-Frames)[0])
            $rows[0] | Should -Be "hello"
            $rows[1] | Should -Be "world"
            (Get-Frames)[0].Contains("$($script:e)[31mworld") | Should -BeTrue
        }

        It "has the command as the title, or the title that is given" {
            Send-Keys Wait, Enter, Wait, Enter

            Invoke-MenuCommand -Command "ping   localhost"
            Invoke-MenuCommand -Command "ping localhost" -Title "Checking the network"

            (Get-ScreenRows -Screen (Get-Frames)[0])[1] | Should -BeLike "*ping localhost*"
            (Get-ScreenRows -Screen (Get-Frames)[-1])[1] | Should -BeLike "*Checking the network*"
        }

        It "says how to scroll and how to stop while the command runs" {
            Add-Output "hello", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            Get-Hint -Screen (Get-Frames)[0] | Should -Be "Running... SHIFT+PGUP/PGDN to scroll, CTRL+C twice to stop"
        }

        It "only draws when something has changed" {
            Add-Output "hello", "", "", "", ""
            Send-Keys Wait, Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            # once with the output and once to say it has finished
            (Get-Frames).Count | Should -Be 2
        }

        It "puts the cursor where the command has it" {
            Add-Output "ab", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            # the terminal starts on row 7 of the window and 2 columns in
            (Get-Frames)[0].EndsWith("$($script:e)[7;5H$($script:e)[?25h") | Should -BeTrue
        }

        It "hides the cursor when the command hid it" {
            Add-Output "ab$($script:e)[?25l", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            (Get-Frames)[0].Contains("$($script:e)[?25h") | Should -BeFalse
            (Get-Frames)[0].EndsWith("$($script:e)[23;1H") | Should -BeTrue
        }

        It "passes on what the terminal answers when the command asks it something" {
            # this asks where the cursor is
            Add-Output "$($script:e)[6n", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written | Should -Be "$($script:e)[1;1R"
        }

        It "gives the cursor and the colours back afterwards" {
            Add-Output "$($script:e)[?25l$($script:e)[31mred"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:screens[-1] | Should -Be "$($script:e)[0m$($script:e)[?25h"
            $script:disposed | Should -Be 1
        }

        It "has ctrl+c come in as a key while it is on screen and puts it back afterwards" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:ctrlC | Should -Be $true, $false
        }

        It "ends the command when the screen itself gets interrupted" {
            Mock -ModuleName CliScrollMenu Write-MenuScreen {
                $script:screens.Add($Text) | Out-Null
                if ($script:screens.Count -eq 1) { throw "interrupted" }
            }
            Add-Output "one", "", ""
            Send-Keys Wait, Wait, Wait, Enter

            { Invoke-MenuCommand -Command "x" } | Should -Throw "interrupted"

            $script:disposed | Should -Be 1
            $script:ctrlC | Should -Be $true, $false
            $script:screens[-1] | Should -Be "$($script:e)[0m$($script:e)[23;1H$($script:e)[?25h"
        }

        It "puts the cursor back under the frame when it is left by an error" {
            # the command has the cursor in the frame, and then reading from it goes wrong
            $script:console | Add-Member -Force -MemberType ScriptMethod -Name Read -Value {
                if ($script:screens.Count -gt 0) { throw "broken" }
                "hello"
            }
            Add-Output "", ""
            Send-Keys Wait, Wait

            { Invoke-MenuCommand -Command "x" } | Should -Throw "*broken*"

            # the frame is 20 rows with the hint and the status under it, so what gets
            # printed next belongs on row 23
            (Get-Frames)[0] | Should -BeLike "*$($script:e)``[7;8H$($script:e)``[``?25h"
            $script:screens[-1] | Should -Be "$($script:e)[0m$($script:e)[23;1H$($script:e)[?25h"
        }
    }

    Context "typing" {
        It "sends the keys to the command" {
            Add-Output "", ""
            Send-Keys a, Enter, UpArrow, Escape, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written | Should -Be "a", "`r", "$($script:e)[A", $script:e
        }

        It "sends a lot of keys in the order they came, with time to draw in between" {
            $typed = 0..199 | ForEach-Object { [string][char](97 + $_ % 26) }
            Add-Output "", "more", "", ""
            Send-Keys $typed
            Send-Keys Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written.Count | Should -Be 200
            ($script:written -join "") | Should -Be ($typed -join "")
            # the frame for "more" was drawn after the first 100
            $script:writtenWhenDrawn | Should -Contain 100
        }

        It "sends nothing for a key that means nothing to a terminal" {
            Add-Output "", ""
            Send-Keys VolumeUp, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written.Count | Should -Be 0
        }

        It "sends the first ctrl+c to the command" {
            Add-Output "", "", ""
            Send-Keys Ctrl+C, Wait, Wait, Wait, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $script:written | Should -Be ([string][char]3)
            $script:killed | Should -Be 0
            $result.Stopped | Should -BeFalse
        }

        It "ends the command on a second ctrl+c within 2 seconds" {
            Add-Output "one", "", "", "", ""
            Send-Keys Ctrl+C, { $script:now = $script:now.AddSeconds(1) }, Ctrl+C, Wait, Wait, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $script:killed | Should -Be 1
            $script:written | Should -Be ([string][char]3)
            Get-Hint -Screen (Get-Frames)[-1] | Should -Be "Stopped with CTRL+C. UP/DOWN to scroll, ENTER to return"
            $result.Stopped | Should -BeTrue
        }

        It "does not say stopped while the command has not ended" {
            # ending it does not work at once here, it runs on for a few rounds
            $script:console | Add-Member -Force -MemberType ScriptMethod -Name Kill -Value { $script:killed++ }
            Add-Output "one", "", "", "", "", ""
            Send-Keys Ctrl+C, { $script:now = $script:now.AddSeconds(1) }, Ctrl+C, Wait, Wait, Wait, Wait, Wait, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $script:killed | Should -Be 1
            $frames = Get-Frames
            Get-Hint -Screen $frames[1] | Should -Be "It has not stopped yet. CTRL+C twice to try again"
            # and when it is gone after all it was the ctrl+c that did it
            Get-Hint -Screen $frames[-1] | Should -Be "Stopped with CTRL+C. UP/DOWN to scroll, ENTER to return"
            $result.Stopped | Should -BeTrue
        }

        It "does not take a character that is typed with AltGr and c for ctrl+c" {
            # the Polish c with an accent is one of those
            $key = New-Object -TypeName System.ConsoleKeyInfo -ArgumentList ([char]0x107), ([ConsoleKey]::C), $false, $true, $true
            $script:keys.Enqueue($key)
            $script:keys.Enqueue($key)
            Add-Output "", "", ""
            Send-Keys Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written | Should -Be ([string][char]0x107), ([string][char]0x107)
            $script:killed | Should -Be 0
        }

        It "sends ctrl+c again when the one before was more than 2 seconds ago" {
            Add-Output "", "", "", ""
            Send-Keys Ctrl+C, { $script:now = $script:now.AddSeconds(3) }, Ctrl+C, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:written | Should -Be ([string][char]3), ([string][char]3)
            $script:killed | Should -Be 0
        }
    }

    Context "scrolling" {
        BeforeEach {
            # 25 lines on a terminal of 10 rows
            $script:lines = (1..25 | ForEach-Object { "line $_" }) -join "`r`n"
        }

        It "shows the last rows of what the command printed" {
            Add-Output $script:lines, ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-TerminalRows -Screen (Get-Frames)[0])
            $rows[0] | Should -Be "line 16"
            $rows[9] | Should -Be "line 25"
        }

        It "goes back a screen with shift+page up and forward again with shift+page down" {
            Add-Output $script:lines, "", "", "", ""
            Send-Keys Wait, Shift+PageUp, Wait, Shift+PageDown, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            @(Get-TerminalRows -Screen $frames[1])[0] | Should -Be "line 6"
            @(Get-TerminalRows -Screen $frames[2])[0] | Should -Be "line 16"
            # and nothing of that went to the command
            $script:written.Count | Should -Be 0
        }

        It "does not go past the first or the last row" {
            Add-Output $script:lines, "", "", "", "", "", ""
            Send-Keys Wait, Shift+PageUp, Shift+PageUp, Shift+PageUp, Wait, Shift+PageDown, Shift+PageDown, Shift+PageDown, Shift+PageDown, Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            @(Get-TerminalRows -Screen $frames[1])[0] | Should -Be "line 1"
            @(Get-TerminalRows -Screen $frames[2])[0] | Should -Be "line 16"
        }

        It "hides the cursor while it is scrolled back" {
            Add-Output $script:lines, "", "", ""
            Send-Keys Wait, Shift+PageUp, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            $frames[0].Contains("$($script:e)[?25h") | Should -BeTrue
            $frames[1].Contains("$($script:e)[?25h") | Should -BeFalse
        }

        It "goes back to the live screen when a key is typed" {
            Add-Output $script:lines, "", "", "", ""
            Send-Keys Wait, Shift+PageUp, Wait, x, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            @(Get-TerminalRows -Screen $frames[1])[0] | Should -Be "line 6"
            @(Get-TerminalRows -Screen $frames[2])[0] | Should -Be "line 16"
            $script:written | Should -Be "x"
        }

        It "stays where it was scrolled to when more output comes" {
            Add-Output $script:lines, "", "`r`nline 26", "", ""
            Send-Keys Wait, Shift+PageUp, Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            # the frame after the scroll and the one after the new line
            @(Get-TerminalRows -Screen $frames[1])[0] | Should -Be "line 6"
            @(Get-TerminalRows -Screen $frames[2])[0] | Should -Be "line 6"
        }

        It "stays where it was scrolled to when the history is full and rows fall out of it" {
            # a history of 20 rows, and 40 lines on a terminal of 10 rows fill it
            $script:maxHistory = 20
            $more = (41..45 | ForEach-Object { "`r`nline $_" }) -join ""
            Add-Output ((1..40 | ForEach-Object { "line $_" }) -join "`r`n"), "", "", $more, "", ""
            Send-Keys Wait, Shift+PageUp, Wait, Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            # the frame after the scroll, and the one after 5 more lines pushed 5 rows out
            @(Get-TerminalRows -Screen $frames[1])[0] | Should -Be "line 21"
            @(Get-TerminalRows -Screen $frames[2])[0] | Should -Be "line 21"
        }

        It "says which lines are on screen" {
            Add-Output $script:lines, "", "", ""
            Send-Keys Wait, Shift+PageUp, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $frames = Get-Frames
            Get-Status -Screen $frames[0] | Should -Be "Lines 16 to 25 of 25"
            Get-Status -Screen $frames[1] | Should -Be "Lines 6 to 15 of 25"
        }

        It "says nothing about lines while there are none" {
            Add-Output "", ""
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            Get-Status -Screen (Get-Frames)[0] | Should -Be ""
        }
    }

    Context "when the command has ended" {
        It "says it has finished, with the exit code" {
            $script:exitCode = 3
            Add-Output "one"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            Get-Hint -Screen (Get-Frames)[-1] | Should -Be "Finished (exit code 3). UP/DOWN to scroll, ENTER to return"
        }

        It "stays on screen until enter is pressed" {
            Add-Output "one"
            Send-Keys Wait, Wait, Wait, x, Wait, Enter

            Invoke-MenuCommand -Command "x"

            (Get-Frames).Count | Should -Be 1
            # a key typed now is not for the command anymore
            $script:written.Count | Should -Be 0
        }

        It "goes back to the menu with escape or ctrl+c as well" {
            Add-Output "one"
            Send-Keys Wait, Escape
            Invoke-MenuCommand -Command "x"

            Add-Output "one"
            Send-Keys Wait, Ctrl+C
            Invoke-MenuCommand -Command "x"

            $script:keys.Count | Should -Be 0
            $script:killed | Should -Be 0
        }

        It "scrolls with the arrows, page up, page down, home and end" {
            Add-Output ((1..25 | ForEach-Object { "line $_" }) -join "`r`n")
            Send-Keys Wait, UpArrow, Wait, PageUp, Wait, Home, Wait, PageDown, Wait, DownArrow, Wait, End, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $first = foreach ($frame in (Get-Frames)) { @(Get-TerminalRows -Screen $frame)[0] }
            $first | Should -Be "line 16", "line 15", "line 5", "line 1", "line 11", "line 12", "line 16"
        }

        It "has no cursor in the frame" {
            Add-Output "one"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            (Get-Frames)[-1].Contains("$($script:e)[?25h") | Should -BeFalse
        }

        It "says so when the command printed nothing" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-TerminalRows -Screen (Get-Frames)[-1])[0] | Should -Be "[No output]"
            Get-Status -Screen (Get-Frames)[-1] | Should -Be ""
        }

        It "returns nothing" {
            Add-Output "one"
            Send-Keys Wait, Enter

            $result = Invoke-MenuCommand -Command "x"

            $result | Should -BeNullOrEmpty
        }

        It "returns the text on the terminal and the exit code with -PassThru" {
            $script:exitCode = 7
            Add-Output "one`r`n$($script:e)[31mtwo$($script:e)[0m`r`n"
            Send-Keys Wait, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $result.Command | Should -Be "x"
            $result.Output | Should -Be "one", "two"
            $result.ExitCode | Should -Be 7
            $result.Stopped | Should -BeFalse
        }
    }

    Context "the size of the window" {
        It "makes the terminal as big as the window lets it be when that changes" {
            Add-Output "", "", ""
            Send-Keys { $script:window = [pscustomobject]@{ Width = 60; Height = 20 } }, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:started | Should -Be "x on 76 by 10"
            $script:resized | Should -Be "56 by 6"
            $script:screen.Columns | Should -Be 56
            $script:screen.Rows | Should -Be 6
            # and the frame is drawn again at the new size
            (Get-ScreenRows -Screen (Get-Frames)[1])[0].Length | Should -Be 60
        }

        It "fits the terminal in what is left when the footer gets more lines" {
            Add-Output "one", "", "two", "", ""
            Send-Keys Wait, { foreach ($number in 1..6) { $global:Display["Key$number"] = "value " * 12 } }, Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            # the footer is 5 rows now and it was 1
            $script:resized | Should -Be "76 by 6"
            $script:screen.Rows | Should -Be 6
            # the frame is as high as before, with the hint and the status under it
            (Get-ScreenRows -Screen (Get-Frames)[-1]).Count | Should -Be 22
            (Get-ScreenRows -Screen (Get-Frames)[-1])[6] | Should -BeLike "*one*"
        }

        It "does not throw in a window that is too small for a frame" {
            $script:window = [pscustomobject]@{ Width = 6; Height = 5 }
            Add-Output "hi", ""
            Send-Keys Wait, Wait, Enter

            { Invoke-MenuCommand -Command "x" } | Should -Not -Throw

            $script:started | Should -Be "x on 2 by 1"
        }
    }

    Context "without a terminal" {
        It "runs the command without a keyboard when the terminal cant be used here" {
            Mock -ModuleName CliScrollMenu Test-MenuTerminalAvailable { $false }
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:startedOldWay | Should -Be "x"
            $script:started.Count | Should -Be 0
        }

        It "runs the command without a keyboard when the terminal does not start" {
            Mock -ModuleName CliScrollMenu Start-MenuTerminal { }
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:startedOldWay | Should -Be "x"
            # ctrl+c is how it was, twice
            $script:ctrlC | Should -Be $true, $false, $true, $false
        }

        It "runs the command without a keyboard with -NoInput" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x" -NoInput

            $script:startedOldWay | Should -Be "x"
            $script:started.Count | Should -Be 0
            Should -Invoke -ModuleName CliScrollMenu Test-MenuTerminalAvailable -Times 0 -Exactly
        }
    }
}

Describe "A real command in the frame" -Skip:($env:OS -ne "Windows_NT") {
    BeforeEach {
        Import-Module $script:manifest -Force
        $global:Display = @{}

        $script:keys = New-Object System.Collections.Queue
        $script:screens = New-Object System.Collections.ArrayList
        $script:waiting = [System.Diagnostics.Stopwatch]::StartNew()

        Mock -ModuleName CliScrollMenu Set-ControlCAsInput { $false }
        Mock -ModuleName CliScrollMenu Test-MenuKeyAvailable {
            if ($script:keys.Count -eq 0) { throw "The test ran out of keys" }

            $last = ""
            if ($script:screens.Count -gt 0) { $last = $script:screens[-1] -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "" }
            if ($last -match $script:keys.Peek().When) { return $true }

            # a real screen would wait forever for a command that does not do what is expected
            if ($script:waiting.Elapsed.TotalSeconds -gt 120) { throw "Waited too long for '$($script:keys.Peek().When)' to show" }
            $false
        }
        Mock -ModuleName CliScrollMenu Read-MenuKey {
            $script:waiting.Restart()
            $script:keys.Dequeue().Key
        }
        Mock -ModuleName CliScrollMenu Write-MenuScreen { $script:screens.Add($Text) | Out-Null }
        Mock -ModuleName CliScrollMenu Get-WindowSize { [pscustomobject]@{ Width = 100; Height = 40 } }
        # the console these tests run on is often not one that knows escape codes
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
    }

    It "answers a question the command asks" {
        Send-KeysWhen -When "name:" -Keys a, b, c, Enter
        Send-KeysWhen -When "Finished" -Keys Enter

        $result = Invoke-MenuCommand -Command '$n = Read-Host "name"; "hi $n"' -Title "test" -PassThru

        $result.Output | Should -Contain "hi abc"
        $result.ExitCode | Should -Be 0
        $result.Stopped | Should -BeFalse
    }

    It "runs a menu of this module inside the frame" {
        $command = "Import-Module '$($script:manifest.Replace("'", "''"))'; " +
            "New-Menu -Name Main -DisplayName 'Inner Menu' | Out-Null; " +
            "New-MenuItem -Name A -DisplayName First -MenuName Main -DisableConfirm -Action { 'picked first' } | Out-Null; " +
            "New-MenuItem -Name B -DisplayName Second -MenuName Main -DisableConfirm -Action { 'picked second' } | Out-Null; " +
            "Add-BuiltInMenuItem -MenuName Main -Item Exit; " +
            "Show-SubMenu -MenuName Main; 'menu closed'"
        Send-KeysWhen -When ">> 1\. First <<" -Keys DownArrow
        Send-KeysWhen -When ">> 2\. Second <<" -Keys Enter
        Send-KeysWhen -When "picked second" -Keys DownArrow
        Send-KeysWhen -When ">> 3\. Exit <<" -Keys Enter
        Send-KeysWhen -When "Finished" -Keys Enter

        $result = Invoke-MenuCommand -Command $command -Title "test" -PassThru

        $plain = $script:screens | ForEach-Object { $_ -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", "" }
        # the menu inside drew its own frame, title and result row
        @($plain | Where-Object { $_ -match "Inner Menu" }).Count | Should -BeGreaterThan 0
        @($plain | Where-Object { $_ -match "DONE=>\[picked second\]" }).Count | Should -BeGreaterThan 0
        $result.Output | Should -Contain "menu closed"
        $result.ExitCode | Should -Be 0
    }

    It "interrupts a command with one ctrl+c" {
        Send-KeysWhen -When "TTL=" -Keys Ctrl+C
        Send-KeysWhen -When "Finished" -Keys Enter

        $result = Invoke-MenuCommand -Command "ping -n 120 127.0.0.1" -Title "test" -PassThru

        $result.Stopped | Should -BeFalse
        $result.Output -join "`n" | Should -Match "TTL="
    }

    It "ends a command that does not listen to ctrl+c with a second one" {
        $command = '"pid=$PID"; [Console]::TreatControlCAsInput = $true; while ($true) { "tick"; Start-Sleep -Seconds 1 }'
        Send-KeysWhen -When "tick" -Keys Ctrl+C, Ctrl+C
        Send-KeysWhen -When "Stopped" -Keys Enter

        $result = Invoke-MenuCommand -Command $command -Title "test" -PassThru

        $result.Stopped | Should -BeTrue
        ($result.Output -join "`n") -match "pid=(\d+)" | Should -BeTrue
        Get-Process -Id ([int]$Matches[1]) -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It "takes a command that prints without stopping" {
        Send-KeysWhen -When "Finished" -Keys Enter

        $result = Invoke-MenuCommand -Command "1..100000" -Title "test" -PassThru

        $result.Output[-1] | Should -Be "100000"
        $result.Output.Count | Should -BeGreaterThan 5000
        $result.ExitCode | Should -Be 0
    }

    It "takes keys while the command prints without a pause" {
        $idFile = Join-Path $TestDrive "flood.txt"
        $command = "Set-Content -Path '$($idFile.Replace("'", "''"))' -Value `$PID; [Console]::TreatControlCAsInput = `$true; while (`$true) { 'tick ' * 10 }"
        Send-KeysWhen -When "tick" -Keys Ctrl+C, Ctrl+C
        Send-KeysWhen -When "Stopped" -Keys Enter

        $result = Invoke-MenuCommand -Command $command -Title "test" -PassThru

        $result.Stopped | Should -BeTrue
        Get-Process -Id ([int](Get-Content -Path $idFile)) -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It "gives the exit code of a command that prints nothing" {
        Send-KeysWhen -When "Finished" -Keys Enter

        $result = Invoke-MenuCommand -Command "exit 5" -Title "test" -PassThru

        $result.ExitCode | Should -Be 5
        @($result.Output).Count | Should -Be 0
    }
}
