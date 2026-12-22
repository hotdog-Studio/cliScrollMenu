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

    It "counts the rows the history had to let go of" {
        $screen = New-Screen -MaxHistory 2
        $screen.DroppedCount | Should -Be 0
        $screen.Feed("1`r`n2`r`n3`r`n4`r`n5`r`n6")

        # 3 rows went off the top and only 2 are kept
        $screen.DroppedCount | Should -Be 1
    }

    It "counts the rows of a history the program cleared as let go of as well" {
        $screen = New-Screen
        $screen.Feed("1`r`n2`r`n3`r`n4`r`n5")
        $screen.Feed("$e[3J")

        $screen.HistoryCount | Should -Be 0
        $screen.DroppedCount | Should -Be 2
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

        It "scrolls no further than there are rows, however many are asked for" {
            $screen = New-FilledScreen
            $screen.Feed("$e[999999S")

            Get-Rows $screen | Should -Be "", "", "", ""
            # the 4 rows that were on screen, and not a history full of empty ones
            $screen.HistoryCount | Should -Be 4
            $screen.GetLineText(0) | Should -Be "aaaa"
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

        It "puts the cursor back where it was when the program saved another place on the alternate screen" {
            $screen = New-Screen -Rows 4
            $screen.Feed("main$e[?1049h$e[3;3H$($e)7$e[?1049l")

            $screen.CursorRow, $screen.CursorColumn | Should -Be 0, 4
        }

        It "keeps the place that was saved on the alternate screen for the next time it is used" {
            $screen = New-Screen -Rows 4
            $screen.Feed("$e[?1049h$e[3;3H$($e)7$e[?1049l$e[?1049h$($e)8")

            $screen.CursorRow, $screen.CursorColumn | Should -Be 2, 2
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

        It "leaves out the control characters above 127" {
            $screen = New-Screen -Rows 4
            $screen.Feed("a$([char]0x80)$([char]0x85)$([char]0x9b)$([char]0x9f)b")

            $screen.GetLineText(0) | Should -Be "ab"
            $screen.CursorColumn | Should -Be 2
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

Describe "Rows of the terminal screen for drawing" {
    BeforeAll {
        # the colour text gets when the program did not ask for one, and the code that
        # switches every colour and attribute off
        $script:d = "$e[97m"
        $script:r = "$e[0m"
    }

    It "makes a plain row as wide as the screen" {
        $screen = New-Screen -Columns 5
        $screen.Feed("ab")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$($d)ab   $r"
    }

    It "makes a row that is not there a blank one" {
        $screen = New-Screen -Columns 5

        $screen.GetLineAnsi(99, $d) | Should -Be "$r$($d)     $r"
    }

    It "keeps the 8 colours and the bright ones" {
        $screen = New-Screen -Columns 5
        $screen.Feed("$e[31mr$e[92mg")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[31mr$r$e[92mg$r$($d)   $r"
    }

    It "keeps the colour <Name>" -ForEach @(
        @{ Name = "200 of the 256"; In = "38;5;200"; Out = "38;5;200" }
        @{ Name = "9 of the 256 as bright red"; In = "38;5;9"; Out = "91" }
        @{ Name = "given as rgb"; In = "38;2;1;2;3"; Out = "38;2;1;2;3" }
        @{ Name = "200 of the 256 with colons"; In = "38:5:200"; Out = "38;5;200" }
        @{ Name = "given as rgb with colons"; In = "38:2:1:2:3"; Out = "38;2;1;2;3" }
        @{ Name = "given as rgb with colons and a colour space"; In = "38:2::1:2:3"; Out = "38;2;1;2;3" }
        @{ Name = "given as rgb with colons and something after it"; In = "38:2::1:2:3;4"; Out = "38;2;1;2;3m$([char]27)[4" }
    ) {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[$($In)mx")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[$($Out)mx$r$($d)  $r"
    }

    It "keeps the background <Name>" -ForEach @(
        @{ Name = "blue"; In = "44"; Out = "44" }
        @{ Name = "bright blue"; In = "104"; Out = "104" }
        @{ Name = "20 of the 256"; In = "48;5;20"; Out = "48;5;20" }
        @{ Name = "given as rgb"; In = "48;2;1;2;3"; Out = "48;2;1;2;3" }
        @{ Name = "given as rgb with colons and a colour space"; In = "48:2::1:2:3"; Out = "48;2;1;2;3" }
    ) {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[$($In)mx$e[m")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$d$e[$($Out)mx$r$($d)  $r"
    }

    It "keeps bold, underline and inverse and switches them off again" {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[1;4;7mx$e[22;24;27my")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$d$e[1m$e[4m$e[7mx$r$($d)y $r"
    }

    It "takes an underline with a style for an underline" {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[31;4:3mx")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[31m$e[4mx$r$($d)  $r"
    }

    It "switches only the underline off with the style that means none" {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[31;4mx$e[4:0my")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[31m$e[4mx$r$e[31my$r$($d) $r"
    }

    It "goes back to the default colour with <Name>" -ForEach @(
        @{ Name = "a reset"; Code = "[m" }
        @{ Name = "a reset with a 0"; Code = "[0m" }
        @{ Name = "39"; Code = "[39m" }
    ) {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[31ma$e$($Code)b")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[31ma$r$($d)b $r"
    }

    It "skips the numbers it does not know in a colour code" {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[3;31;58mx")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$e[31mx$r$($d)  $r"
    }

    It "gives what gets erased the background of that moment" {
        $screen = New-Screen -Columns 3
        $screen.Feed("$e[44m$e[K$e[m")

        $screen.GetLineAnsi(0, $d) | Should -Be "$r$d$e[44m   $r"
        $screen.LineCount | Should -Be 1
    }
}

Describe "Wide characters on the terminal screen" {
    BeforeAll {
        $script:wide = [string][char]0x6F22
        $script:emoji = [char]::ConvertFromUtf32(0x1F600)
        $script:accent = [string][char]0x0301
    }

    It "gives a wide character two cells" {
        $screen = New-Screen -Columns 5
        $screen.Feed("$($wide)a")

        $screen.GetLineText(0) | Should -Be "$($wide)a"
        $screen.CursorColumn | Should -Be 3
        # one character, the a and 2 spaces fill the 5 cells
        $screen.GetLineAnsi(0, "") | Should -Be "$e[0m$($wide)a  $e[0m"
    }

    It "keeps an emoji whole and gives it two cells" {
        $screen = New-Screen -Columns 5
        $screen.Feed($emoji)

        $screen.GetLineText(0) | Should -Be $emoji
        $screen.CursorColumn | Should -Be 2
    }

    It "gives <Name> two cells" -ForEach @(
        @{ Name = "a rocket"; Code = 0x1F680 }
        @{ Name = "a green tick box"; Code = 0x2705 }
        @{ Name = "a red cross"; Code = 0x274C }
        @{ Name = "sparkles"; Code = 0x2728 }
        @{ Name = "a lightning bolt"; Code = 0x26A1 }
        @{ Name = "a star"; Code = 0x2B50 }
        @{ Name = "a watch"; Code = 0x231A }
        @{ Name = "an orange circle"; Code = 0x1F7E0 }
        @{ Name = "a ballet shoe"; Code = 0x1FA70 }
    ) {
        $screen = New-Screen -Columns 5
        $screen.Feed([char]::ConvertFromUtf32($Code) + "x")

        $screen.CursorColumn | Should -Be 3
    }

    It "gives <Name> one cell" -ForEach @(
        @{ Name = "a tick"; Code = 0x2713 }
        @{ Name = "an arrow"; Code = 0x2192 }
        @{ Name = "a dot"; Code = 0x25CF }
        @{ Name = "a line of a box"; Code = 0x2500 }
    ) {
        $screen = New-Screen -Columns 5
        $screen.Feed([char]::ConvertFromUtf32($Code) + "x")

        $screen.CursorColumn | Should -Be 2
    }

    It "keeps a combining mark with its letter" {
        $screen = New-Screen -Columns 5
        $screen.Feed("e$($accent)x")

        $screen.GetLineText(0) | Should -Be "e$($accent)x"
        $screen.CursorColumn | Should -Be 2
    }

    It "stops piling marks on one letter at some point" {
        $screen = New-Screen -Columns 5
        $screen.Feed("e" + ($accent * 1000) + "x")

        $screen.GetLineText(0) | Should -BeLike "e$($accent)*$($accent)x"
        $screen.GetLineText(0).Length | Should -BeLessThan 40
    }

    It "puts a wide character that does not fit on the next row" {
        $screen = New-Screen
        $screen.Feed("123456789$wide")

        $screen.GetLineText(0) | Should -Be "123456789"
        $screen.GetLineText(1) | Should -Be $wide
    }

    It "leaves no half character behind when a wide one is written over" {
        $screen = New-Screen -Columns 5
        $screen.Feed("$wide$e[2Gx")

        $screen.GetLineText(0) | Should -Be " x"
    }

    It "does not make a row wider than the screen when a wide character is cut in half" {
        $screen = New-Screen -Columns 6
        $screen.Feed("abcd$wide`r`n`r`n`r`n")
        $screen.Resize(5, 3)

        $screen.GetLineAnsi(0, "") | Should -Be "$e[0mabcd $e[0m"
    }
}

Describe "The width of a row of the terminal screen" {
    # A row that is drawn wider than the screen breaks the frame around it, and the screen
    # under it. These leave half of a wide character behind in one way or another
    It "stays as wide as the screen after <Name>" -ForEach @(
        @{ Name = "deleting the second half of a wide character"; Text = "Wabcdefgh"; Codes = "[1;2H", "[P" }
        @{ Name = "deleting a wide character"; Text = "Wabcdefgh"; Codes = "[1;1H", "[P" }
        @{ Name = "inserting in the middle of a wide character"; Text = "Wabcdefgh"; Codes = "[1;2H", "[@" }
        @{ Name = "inserting in front of a wide character"; Text = "Wabcdefgh"; Codes = "[1;1H", "[@" }
        @{ Name = "pushing half of a wide character off the end"; Text = "abcdefghW"; Codes = "[1;1H", "[@" }
        @{ Name = "pushing a wide character to the last column"; Text = "abcdefgWh"; Codes = "[1;1H", "[@" }
        @{ Name = "erasing the first half of a wide character"; Text = "Wabcdefgh"; Codes = "[1;1H", "[X" }
        @{ Name = "erasing the second half of a wide character"; Text = "Wabcdefgh"; Codes = "[1;2H", "[X" }
        @{ Name = "erasing up to the middle of a wide character"; Text = "abcWdefgh"; Codes = "[1;5H", "[1K" }
        @{ Name = "erasing from the middle of a wide character"; Text = "abcWdefgh"; Codes = "[1;5H", "[K" }
    ) {
        $wide = [string][char]0x6F22
        $screen = New-Screen
        $screen.Feed($Text.Replace("W", $wide))
        foreach ($code in $Codes) { $screen.Feed("$e$code") }

        $plain = $screen.GetLineAnsi(0, "") -replace "$e\[[0-9;]*m", ""
        # the wide character is one character in the text and 2 cells on screen
        $cells = $plain.Length + ($plain.Length - $plain.Replace($wide, "").Length)

        $cells | Should -Be 10
    }
}

Describe "The text of the terminal screen" {
    It "joins rows that were wrapped" {
        $screen = New-Screen
        $screen.Feed("abcdefghijklmnopqrstuvwxy")

        $screen.GetText() | Should -Be "abcdefghijklmnopqrstuvwxy"
    }

    It "joins a row that ended early because a wide character did not fit" {
        $screen = New-Screen
        $wide = [string][char]0x6F22
        $screen.Feed("123456789$wide")

        $screen.GetText() | Should -Be "123456789$wide"
    }

    It "keeps rows apart that were not wrapped" {
        $screen = New-Screen
        $screen.Feed("0123456789`r`nab")

        $screen.GetText() | Should -Be "0123456789", "ab"
    }

    It "leaves out colour codes, spaces at the end and empty lines at the end" {
        $screen = New-Screen
        $screen.Feed("$e[31mab  `r`n`r`n")

        @($screen.GetText()).Count | Should -Be 1
        $screen.GetText() | Should -Be "ab"
    }

    It "keeps an empty line in the middle" {
        $screen = New-Screen
        $screen.Feed("a`r`n`r`nb")

        $screen.GetText() | Should -Be "a", "", "b"
    }

    It "has the history in it" {
        $screen = New-Screen
        $screen.Feed("1`r`n2`r`n3`r`n4`r`n5`r`n6")

        $screen.GetText() | Should -Be "1", "2", "3", "4", "5", "6"
    }

    It "is the normal screen when the program ended on the alternate one" {
        $screen = New-Screen
        $screen.Feed("main$e[?1049halt")

        $screen.GetText() | Should -Be "main"
    }

    It "is nothing when nothing was written" {
        $screen = New-Screen

        @($screen.GetText()).Count | Should -Be 0
    }
}

Describe "Resizing the terminal screen" {
    It "pads the rows when it gets wider" {
        $screen = New-Screen -Columns 5
        $screen.Feed("ab")
        $screen.Resize(8, 3)

        $screen.Columns | Should -Be 8
        $screen.GetLineAnsi(0, "") | Should -Be "$e[0mab      $e[0m"
    }

    It "cuts the rows when it gets narrower" {
        $screen = New-Screen
        $screen.Feed("0123456789")
        $screen.Resize(5, 3)

        $screen.GetLineText(0) | Should -Be "01234"
        $screen.CursorColumn | Should -Be 4
    }

    It "keeps the row with the cursor when it gets fewer rows" {
        $screen = New-Screen -Rows 4
        $screen.Feed("1`r`n2`r`n3`r`n4")
        $screen.Resize(10, 2)

        $screen.Rows | Should -Be 2
        $screen.HistoryCount | Should -Be 2
        $screen.CursorRow | Should -Be 1
        $screen.GetText() | Should -Be "1", "2", "3", "4"
    }

    It "adds empty rows at the bottom when it gets more rows" {
        $screen = New-Screen
        $screen.Feed("1`r`n2")
        $screen.Resize(10, 5)

        $screen.CursorRow | Should -Be 1
        $screen.Feed("`r`n3`r`n4`r`n5")
        $screen.HistoryCount | Should -Be 0
        $screen.CursorRow | Should -Be 4
    }

    It "cuts a row of the history to the new width" {
        $screen = New-Screen
        $screen.Feed("0123456789`r`n2`r`n3`r`n4")
        $screen.Resize(5, 3)

        $screen.GetLineAnsi(0, "") | Should -Be "$e[0m01234$e[0m"
    }

    It "scrolls the whole screen again after a scroll region and a resize" {
        $screen = New-Screen -Rows 4
        $screen.Feed("$e[2;3r")
        $screen.Resize(10, 3)
        $screen.Feed("$e[3;1H1`r`n2")

        $screen.HistoryCount | Should -Be 1
    }

    It "resizes the normal screen as well while the alternate one is up" {
        $screen = New-Screen
        $screen.Feed("main$e[?1049h")
        $screen.Resize(6, 2)
        $screen.Feed("$e[?1049l")

        $screen.GetLineAnsi(0, "") | Should -Be "$e[0mmain  $e[0m"
        $screen.HistoryCount | Should -Be 0
    }

    It "is never smaller than 1 by 1" {
        $screen = New-Screen
        $screen.Resize(0, 0)
        $screen.Feed("abc")

        $screen.Columns, $screen.Rows | Should -Be 1, 1
    }
}
