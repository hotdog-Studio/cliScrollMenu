# Tests for the screen of the terminal that a command runs on (Private\TerminalScreen.cs).
# It is fed what a program would send and then asked what is on it, there is no real
# program and no console in here.

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"
    Import-Module $script:manifest -Force

    # the C# only gets compiled when it is first needed
    InModuleScope CliScrollMenu { Initialize-MenuTerminal } | Should -BeTrue

    $script:e = [string][char]27
    $script:bell = [string][char]7

    function New-Screen
    {
        Param([int]$Columns = 10, [int]$Rows = 3, [int]$MaxHistory = 5000)

        New-Object -TypeName CliScrollMenu.TerminalScreen -ArgumentList $Columns, $Rows, $MaxHistory
    }

    # every line there is, the history first and then the rows of the screen that have text
    function Get-Lines
    {
        Param($Screen)

        for ($i = 0; $i -lt $Screen.LineCount; $i++)
        {
            $Screen.GetLineText($i)
        }
    }
}

Describe "Text on the terminal screen" {
    It "shows text where the cursor is" {
        $screen = New-Screen
        $screen.Feed("abc")

        Get-Lines $screen | Should -Be "abc"
        $screen.CursorRow | Should -Be 0
        $screen.CursorColumn | Should -Be 3
    }

    It "goes to the next row on CR LF" {
        $screen = New-Screen
        $screen.Feed("ab`r`ncd")

        Get-Lines $screen | Should -Be "ab", "cd"
    }

    It "keeps the column on a line feed" {
        $screen = New-Screen
        $screen.Feed("ab`ncd")

        Get-Lines $screen | Should -Be "ab", "  cd"
    }

    It "goes back to the start of the row on a carriage return" {
        $screen = New-Screen
        $screen.Feed("abc`rX")

        Get-Lines $screen | Should -Be "Xbc"
    }

    It "moves one cell back on a backspace and stops at the first column" {
        $screen = New-Screen
        $screen.Feed("ab`b`b`bX")

        Get-Lines $screen | Should -Be "Xb"
    }

    It "goes to the next stop of 8 on a tab" {
        $screen = New-Screen -Columns 20
        $screen.Feed("a`tb")

        Get-Lines $screen | Should -Be "a       b"
        $screen.CursorColumn | Should -Be 9
    }

    It "wraps at the last column" {
        $screen = New-Screen
        $screen.Feed("0123456789ab")

        Get-Lines $screen | Should -Be "0123456789", "ab"
    }

    It "does not wrap until the next character comes" {
        # a row that is exactly full and then a new line must not leave an empty row behind
        $screen = New-Screen
        $screen.Feed("0123456789`r`nab")

        Get-Lines $screen | Should -Be "0123456789", "ab"
    }

    It "scrolls when a line feed comes on the last row" {
        $screen = New-Screen
        $screen.Feed("1`r`n2`r`n3`r`n4")

        $screen.HistoryCount | Should -Be 1
        Get-Lines $screen | Should -Be "1", "2", "3", "4"
        $screen.CursorRow | Should -Be 2
    }

    It "keeps no more history than it was told to" {
        $screen = New-Screen -MaxHistory 2
        $screen.Feed("1`r`n2`r`n3`r`n4`r`n5`r`n6")

        $screen.HistoryCount | Should -Be 2
        Get-Lines $screen | Should -Be "2", "3", "4", "5", "6"
    }

    It "counts lines up to the last row with text" {
        $screen = New-Screen
        $screen.Feed("a`r`n")

        $screen.LineCount | Should -Be 1
    }

    It "has no lines when nothing was written" {
        $screen = New-Screen

        $screen.LineCount | Should -Be 0
        $screen.GetLineText(0) | Should -Be ""
    }

    It "ignores a bell" {
        $screen = New-Screen
        $screen.Feed("a$($bell)b")

        Get-Lines $screen | Should -Be "ab"
    }
}

Describe "Escape codes on the terminal screen" {
    BeforeAll {
        # a screen of 10 by 4 with a letter on every row
        function New-FilledScreen
        {
            $screen = New-Screen -Rows 4
            $screen.Feed("aaaa`r`nbbbb`r`ncccc`r`ndddd")
            $screen
        }

        # the 4 rows of the screen itself, also the empty ones
        function Get-Rows
        {
            Param($Screen)

            for ($i = 0; $i -lt $Screen.Rows; $i++)
            {
                $Screen.GetLineText($Screen.HistoryCount + $i)
            }
        }
    }

    Context "moving the cursor" {
        It "moves the cursor to a position" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2;3HX")

            $screen.GetLineText(1) | Should -Be "  X"
        }

        It "takes f as it takes H" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2;3fX")

            $screen.GetLineText(1) | Should -Be "  X"
        }

        It "moves to the top left without numbers" {
            $screen = New-Screen -Rows 4
            $screen.Feed("ab$e[HX")

            $screen.GetLineText(0) | Should -Be "Xb"
        }

        It "moves up, down, forward and back" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[3;5H$e[A$e[2C$e[B$e[3D")

            $screen.CursorRow | Should -Be 2
            $screen.CursorColumn | Should -Be 3
        }

        It "moves to a column and to a row" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[5G$e[3d")

            $screen.CursorRow | Should -Be 2
            $screen.CursorColumn | Should -Be 4
        }

        It "goes to the start of the next and of the previous row" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2;5H$e[E")
            $screen.CursorRow, $screen.CursorColumn | Should -Be 2, 0

            $screen.Feed("$e[3;5H$e[F")
            $screen.CursorRow, $screen.CursorColumn | Should -Be 1, 0
        }

        It "does not move outside the screen" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[99;99H")
            $screen.CursorRow, $screen.CursorColumn | Should -Be 3, 9

            $screen.Feed("$e[99A$e[99D")
            $screen.CursorRow, $screen.CursorColumn | Should -Be 0, 0
        }

        It "saves and restores the cursor with <Name>" -ForEach @(
            @{ Name = "ESC 7 and ESC 8"; Save = "$([char]27)7"; Restore = "$([char]27)8" }
            @{ Name = "s and u"; Save = "$([char]27)[s"; Restore = "$([char]27)[u" }
        ) {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2;2H$Save$e[H$($Restore)X")

            $screen.GetLineText(1) | Should -Be " X"
        }
    }

    Context "erasing" {
        It "erases from the cursor to the end of the row" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abcdef$e[4G$e[K")

            $screen.GetLineText(0) | Should -Be "abc"
        }

        It "erases from the start of the row to the cursor" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abcdef$e[4G$e[1K")

            $screen.GetLineText(0) | Should -Be "    ef"
        }

        It "erases the whole row" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abcdef$e[4G$e[2K")

            $screen.GetLineText(0) | Should -Be ""
            $screen.CursorColumn | Should -Be 3
        }

        It "erases the display below the cursor" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;3H$e[J")

            Get-Rows $screen | Should -Be "aaaa", "bb", "", ""
        }

        It "erases the display above the cursor" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;3H$e[1J")

            Get-Rows $screen | Should -Be "", "   b", "cccc", "dddd"
        }

        It "erases the whole display and leaves the cursor where it is" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;3H$e[2J")

            Get-Rows $screen | Should -Be "", "", "", ""
            $screen.CursorRow, $screen.CursorColumn | Should -Be 1, 2
        }

        It "erases characters without moving the rest" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abcdef$e[2G$e[3X")

            $screen.GetLineText(0) | Should -Be "a   ef"
        }
    }

    Context "inserting and deleting" {
        It "inserts characters" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abc$e[2G$e[2@")

            $screen.GetLineText(0) | Should -Be "a  bc"
        }

        It "deletes characters" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abcdef$e[2G$e[2P")

            $screen.GetLineText(0) | Should -Be "adef"
        }

        It "inserts and deletes rows" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;1H$e[L")
            Get-Rows $screen | Should -Be "aaaa", "", "bbbb", "cccc"

            $screen.Feed("$e[M")
            Get-Rows $screen | Should -Be "aaaa", "bbbb", "cccc", ""
        }
    }

    Context "scrolling" {
        It "scrolls only inside a scroll region" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;3r$e[3;1H`n")

            Get-Rows $screen | Should -Be "aaaa", "cccc", "", "dddd"
            $screen.HistoryCount | Should -Be 0
        }

        It "puts the cursor in the top left when a scroll region is set" {
            $screen = New-FilledScreen
            $screen.Feed("$e[2;3r")

            $screen.CursorRow, $screen.CursorColumn | Should -Be 0, 0
        }

        It "scrolls up and down on request" {
            $screen = New-FilledScreen
            $screen.Feed("$e[S")
            Get-Rows $screen | Should -Be "bbbb", "cccc", "dddd", ""
            $screen.HistoryCount | Should -Be 1

            $screen.Feed("$e[2T")
            Get-Rows $screen | Should -Be "", "", "bbbb", "cccc"
        }

        It "scrolls down on a reverse index in the top row" {
            $screen = New-FilledScreen
            $screen.Feed("$e[H$($e)M")

            Get-Rows $screen | Should -Be "", "aaaa", "bbbb", "cccc"
        }

        It "scrolls up on an index in the last row" {
            $screen = New-FilledScreen
            $screen.Feed("$($e)D")

            Get-Rows $screen | Should -Be "bbbb", "cccc", "dddd", ""
            $screen.CursorColumn | Should -Be 4
        }

        It "scrolls up and goes to the first column on a next line in the last row" {
            $screen = New-FilledScreen
            $screen.Feed("$($e)E")

            Get-Rows $screen | Should -Be "bbbb", "cccc", "dddd", ""
            $screen.CursorColumn | Should -Be 0
        }
    }

    Context "modes" {
        It "hides and shows the cursor" {
            $screen = New-Screen -Rows 4
            $screen.CursorVisible | Should -BeTrue

            $screen.Feed("$e[?25l")
            $screen.CursorVisible | Should -BeFalse

            $screen.Feed("$e[?25h")
            $screen.CursorVisible | Should -BeTrue
        }

        It "switches to the alternate screen and back with ?<Mode>" -ForEach @(
            @{ Mode = 1049 }
            @{ Mode = 1047 }
            @{ Mode = 47 }
        ) {
            $screen = New-Screen -Rows 4
            $screen.Feed("main$e[?$($Mode)h")
            $screen.AlternateScreen | Should -BeTrue
            Get-Rows $screen | Should -Be "", "", "", ""

            $screen.Feed("alt")
            (Get-Rows $screen)[0] | Should -Match "alt"

            $screen.Feed("$e[?$($Mode)l")
            $screen.AlternateScreen | Should -BeFalse
            Get-Rows $screen | Should -Be "main", "", "", ""
            $screen.HistoryCount | Should -Be 0
        }

        It "puts the cursor back where it was when ?1049 is left" {
            $screen = New-Screen -Rows 4
            $screen.Feed("main$e[?1049h$e[3;3H$e[?1049l")

            $screen.CursorRow, $screen.CursorColumn | Should -Be 0, 4
        }

        It "keeps nothing of the alternate screen in the history" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[?1049h1`r`n2`r`n3`r`n4`r`n5`r`n6$e[?1049l")

            $screen.HistoryCount | Should -Be 0
        }

        It "stays on the last column when wrapping is off" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[?7l0123456789ab")

            Get-Rows $screen | Should -Be "012345678b", "", "", ""
        }

        It "wraps again when wrapping is back on" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[?7l$e[?7h0123456789ab")

            Get-Rows $screen | Should -Be "0123456789", "ab", "", ""
        }
    }

    Context "what it does not show" {
        It "swallows a window title that ends with <Name>" -ForEach @(
            @{ Name = "a bell"; End = "$([char]7)" }
            @{ Name = "ESC \"; End = "$([char]27)\" }
        ) {
            $screen = New-Screen -Rows 4
            $screen.Feed("a$e]0;C:\some\title$($End)b")

            $screen.GetLineText(0) | Should -Be "ab"
        }

        It "swallows <Name>" -ForEach @(
            @{ Name = "bracketed paste mode"; Code = "$([char]27)[?2004h" }
            @{ Name = "win32 input mode"; Code = "$([char]27)[?9001h" }
            @{ Name = "focus reports"; Code = "$([char]27)[?1004h" }
            @{ Name = "a mouse mode"; Code = "$([char]27)[?1000h" }
            @{ Name = "a window report"; Code = "$([char]27)[23;0;0t" }
            @{ Name = "the keypad modes"; Code = "$([char]27)=$([char]27)>" }
            @{ Name = "a character set"; Code = "$([char]27)(B" }
            @{ Name = "a private colour code"; Code = "$([char]27)[?4m" }
            @{ Name = "a device control string"; Code = "$([char]27)Pxyz$([char]27)\" }
            @{ Name = "a cursor shape"; Code = "$([char]27)[2 q" }
            @{ Name = "a code nobody knows"; Code = "$([char]27)[1;2;3y" }
        ) {
            $screen = New-Screen -Rows 4
            $screen.Feed("a$($Code)b")

            $screen.GetLineText(0) | Should -Be "ab"
            $screen.LineCount | Should -Be 1
        }

        It "takes a sequence that comes in two pieces" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2")
            $screen.Feed(";3HX")

            $screen.GetLineText(1) | Should -Be "  X"
        }

        It "takes a sequence that is cut right after the escape" {
            $screen = New-Screen -Rows 4
            $screen.Feed("a$e")
            $screen.Feed("[2;3HX")

            Get-Rows $screen | Should -Be "a", "  X", "", ""
        }

        It "does what a control character inside a sequence says" {
            $screen = New-Screen -Rows 4
            $screen.Feed("abc$e[2`rG")

            $screen.CursorColumn | Should -Be 1
        }
    }

    Context "questions from the program" {
        It "answers where the cursor is" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[2;3H$e[6n")

            $screen.TakeReplies() | Should -Be "$e[2;3R"
            $screen.TakeReplies() | Should -Be ""
        }

        It "answers what it is" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[c")

            $screen.TakeReplies() | Should -Be "$e[?1;0c"
        }

        It "answers that it is fine" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[5n")

            $screen.TakeReplies() | Should -Be "$e[0n"
        }
    }
}
