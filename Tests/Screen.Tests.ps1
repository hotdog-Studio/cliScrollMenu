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
