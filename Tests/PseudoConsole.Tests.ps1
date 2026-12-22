# Tests that start real commands on a pseudo console (Private\PseudoConsole.cs), the way
# Invoke-MenuCommand does to give a command a keyboard and a screen. There is no menu in
# here: what the command sends is fed to a screen and the tests look at that.

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"
    Import-Module $script:manifest -Force

    $script:terminals = New-Object System.Collections.ArrayList

    function Start-Terminal
    {
        Param([string]$Command, [int]$Columns = 80, [int]$Rows = 10)

        $terminal = InModuleScope CliScrollMenu -Parameters @{ Command = $Command; Columns = $Columns; Rows = $Rows } {
            Start-MenuTerminal -Command $Command -Columns $Columns -Rows $Rows
        }
        if ($terminal) { $script:terminals.Add($terminal) | Out-Null }
        $terminal
    }

    # Moves what the command sends to the screen until the script block says it has seen
    # enough. False when that took longer than it should
    function Wait-Terminal
    {
        Param($Terminal, [scriptblock]$Until, [int]$Seconds = 60)

        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($watch.Elapsed.TotalSeconds -lt $Seconds)
        {
            $text = $Terminal.Console.Read(65536)
            if ($text.Length -gt 0)
            {
                $Terminal.Screen.Feed($text)
                $reply = $Terminal.Screen.TakeReplies()
                if ($reply) { $Terminal.Console.Write($reply) }
            }
            if (& $Until) { return $true }
            if ($text.Length -eq 0) { Start-Sleep -Milliseconds 20 }
        }
        $false
    }

    function Wait-TerminalEnd
    {
        Param($Terminal, [int]$Seconds = 60)

        Wait-Terminal -Terminal $Terminal -Seconds $Seconds -Until { $Terminal.Console.HasExited -and $Terminal.Console.OutputEnded }
    }

    function Wait-TerminalText
    {
        Param($Terminal, [string]$Pattern)

        Wait-Terminal -Terminal $Terminal -Until { ($Terminal.Screen.GetText() -join "`n") -match $Pattern }
    }

    # the ping that a command started, found by the process that is its parent
    function Get-Ping
    {
        Param([int]$ParentId)

        Get-CimInstance -ClassName Win32_Process -Filter "ParentProcessId = $ParentId AND Name = 'PING.EXE'"
    }

    function Wait-NoProcess
    {
        Param([int]$Id, [int]$Seconds = 20)

        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        while ($watch.Elapsed.TotalSeconds -lt $Seconds)
        {
            if (-not (Get-Process -Id $Id -ErrorAction SilentlyContinue)) { return $true }
            Start-Sleep -Milliseconds 100
        }
        $false
    }
}

Describe "A command on a pseudo console" -Skip:($env:OS -ne "Windows_NT") {
    AfterEach {
        foreach ($terminal in $script:terminals) { $terminal.Console.Dispose() }
        $script:terminals.Clear()
    }

    It "shows what the command prints and gives its exit code" {
        $terminal = Start-Terminal -Command "'one'; 'two'; cmd /c exit 3"

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Be "one", "two"
        $terminal.Console.ExitCode | Should -Be 3
    }

    It "gives the command a console of the size that was asked for" {
        $terminal = Start-Terminal -Columns 60 -Rows 8 -Command "[Console]::WindowWidth; [Console]::WindowHeight; [Console]::IsInputRedirected"

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Be "60", "8", "False"
    }

    It "answers a question the command asks" {
        $terminal = Start-Terminal -Command "`$n = Read-Host 'name'; `"hi `$n`""

        Wait-TerminalText $terminal "name:" | Should -BeTrue
        $terminal.Console.Write("abc`r")

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Contain "hi abc"
    }

    It "passes an arrow key on to the command" {
        $terminal = Start-Terminal -Command "'ready'; `$k = [Console]::ReadKey(`$true); `"key=`$(`$k.Key)`""

        Wait-TerminalText $terminal "ready" | Should -BeTrue
        $terminal.Console.Write("$([char]27)[A")

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Contain "key=UpArrow"
    }

    It "keeps a character whole that is typed as two halves" {
        # a character outside the first 65536 comes from the keyboard as 2 keys
        $terminal = Start-Terminal -Command "`$s = Read-Host 'face'; (`$s.ToCharArray() | ForEach-Object { '{0:X4}' -f [int]`$_ }) -join '+'"

        Wait-TerminalText $terminal "face:" | Should -BeTrue
        $terminal.Console.Write([string][char]0xD83D)
        $terminal.Console.Write([string][char]0xDE00)
        $terminal.Console.Write("`r")

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Contain "D83D+DE00"
    }

    It "interrupts the command with ctrl+c" {
        $terminal = Start-Terminal -Command "ping -n 120 127.0.0.1"

        Wait-TerminalText $terminal "TTL=" | Should -BeTrue
        $terminal.Console.Write([string][char]3)

        Wait-TerminalEnd $terminal -Seconds 20 | Should -BeTrue
    }

    It "ends the command and the program it started" {
        $terminal = Start-Terminal -Command "ping -n 120 127.0.0.1"
        Wait-TerminalText $terminal "TTL=" | Should -BeTrue
        $ping = @(Get-Ping -ParentId $terminal.Console.ProcessId)
        $ping.Count | Should -Be 1

        $terminal.Console.Kill()

        $terminal.Console.HasExited | Should -BeTrue
        Wait-NoProcess -Id $ping[0].ProcessId | Should -BeTrue
        Wait-TerminalEnd $terminal -Seconds 20 | Should -BeTrue
    }

    It "ends the command when it is disposed" {
        $terminal = Start-Terminal -Command "ping -n 120 127.0.0.1"
        Wait-TerminalText $terminal "TTL=" | Should -BeTrue
        $ping = @(Get-Ping -ParentId $terminal.Console.ProcessId)
        $ping.Count | Should -Be 1

        $terminal.Console.Dispose()

        $terminal.Console.HasExited | Should -BeTrue
        Wait-NoProcess -Id $ping[0].ProcessId | Should -BeTrue
        # a second time is not a problem
        { $terminal.Console.Dispose() } | Should -Not -Throw
    }

    It "leaves a program alone that the command started and did not wait for" {
        $terminal = Start-Terminal -Command "(Start-Process ping -ArgumentList '-n 60 127.0.0.1' -WindowStyle Hidden -PassThru).Id"
        Wait-TerminalEnd $terminal | Should -BeTrue
        $id = [int]($terminal.Screen.GetText() | Select-Object -First 1)

        try
        {
            $terminal.Console.Dispose()
            Start-Sleep -Milliseconds 500

            Get-Process -Id $id -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
        finally
        {
            Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
        }
    }

    It "does not leave the command behind when its PowerShell ends" {
        $command = "Import-Module '$($script:manifest.Replace("'", "''"))'; `$t = & (Get-Module CliScrollMenu) { Start-MenuTerminal -Command 'ping -n 120 127.0.0.1' -Columns 80 -Rows 10 }; Start-Sleep -Seconds 3; `$t.Console.ProcessId"
        $id = & (Get-Process -Id $PID).Path -NoProfile -Command $command

        [int]"$id" | Should -BeGreaterThan 0
        Wait-NoProcess -Id ([int]"$id") | Should -BeTrue
    }

    It "tells the command about a new size" {
        $terminal = Start-Terminal -Columns 60 -Rows 8 -Command "'ready'; Start-Sleep -Seconds 3; [Console]::WindowWidth"

        Wait-TerminalText $terminal "ready" | Should -BeTrue
        $terminal.Console.Resize(40, 5)
        $terminal.Screen.Resize(40, 5)

        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText() | Should -Contain "40"
    }

    It "takes a lot of output without losing any" {
        $terminal = Start-Terminal -Command "1..100000"

        Wait-TerminalEnd $terminal -Seconds 300 | Should -BeTrue
        $text = $terminal.Screen.GetText()
        $text[-1] | Should -Be "100000"
        $terminal.Screen.HistoryCount | Should -Be 5000
        # the rows on screen follow straight on from the history, nothing is missing in between
        $text[-11..-1] | Should -Be (99990..100000)
    }

    It "makes the command wait when nobody reads what it prints" {
        # about 5 million characters, a lot more than is kept for a reader that is behind
        $file = Join-Path $TestDrive "big.txt"
        $line = "x" * 78
        [System.IO.File]::WriteAllLines($file, [string[]](@(1..60000 | ForEach-Object { $line }) + "the end"))
        $terminal = Start-Terminal -Command "cmd /c type `"$file`""

        Start-Sleep -Seconds 4
        $unread = $terminal.Console.Read([int]::MaxValue)

        $unread.Length | Should -BeLessThan 1100000
        $terminal.Console.HasExited | Should -BeFalse
        # and none of it is lost when it does get read
        $terminal.Screen.Feed($unread)
        Wait-TerminalEnd $terminal | Should -BeTrue
        $terminal.Screen.GetText()[-1] | Should -Be "the end"
    }

    It "takes what is typed straight away, also while the command waits to be read" {
        $file = Join-Path $TestDrive "more.txt"
        $line = "x" * 78
        [System.IO.File]::WriteAllLines($file, [string[]](1..60000 | ForEach-Object { $line }))
        $terminal = Start-Terminal -Command "cmd /c type `"$file`""
        Start-Sleep -Seconds 4

        # typed from another thread, so that a Write that hangs does not hang the test
        $typing = [powershell]::Create()
        $typing.AddScript({ Param($console, $text) $console.Write($text) }).AddArgument($terminal.Console).AddArgument("x" * 100000) | Out-Null
        $waiting = $typing.BeginInvoke()
        try
        {
            $waiting.AsyncWaitHandle.WaitOne(10000) | Should -BeTrue
        }
        finally
        {
            # ending the command also lets go of a Write that hangs
            $terminal.Console.Dispose()
            if ($waiting.AsyncWaitHandle.WaitOne(10000)) { $typing.Dispose() }
        }
    }

    It "ends the output when reading it runs into something nobody thought of" {
        # What reads the output runs on a thread of its own, and an error that gets out of a
        # thread ends PowerShell. A console that was never started has nothing to read from
        $console = [Activator]::CreateInstance([CliScrollMenu.PseudoConsole], $true)
        $read = [CliScrollMenu.PseudoConsole].GetMethod("ReadOutput", [System.Reflection.BindingFlags]"Instance, NonPublic")

        { $read.Invoke($console, $null) } | Should -Not -Throw
        $console.OutputEnded | Should -BeTrue
    }

    It "keeps characters outside ASCII whole" {
        $terminal = Start-Terminal -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; ([string][char]0xE9) * 20000"

        Wait-TerminalEnd $terminal | Should -BeTrue
        $text = $terminal.Screen.GetText() -join ""
        $text.Length | Should -Be 20000
        ($text -replace [string][char]0xE9, "").Length | Should -Be 0
    }

    It "does not wait for output that is not there" {
        $terminal = Start-Terminal -Command "Start-Sleep -Seconds 5"

        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        $terminal.Console.Read(65536) | Out-Null
        $watch.ElapsedMilliseconds | Should -BeLessThan 1000
        $terminal.Console.HasExited | Should -BeFalse
        $terminal.Console.OutputEnded | Should -BeFalse
    }

    It "gives nothing back when the pseudo console can not be started" {
        { $script:nothing = Start-Terminal -Command "'never'" -Columns 0 } | Should -Not -Throw

        $script:nothing | Should -BeNullOrEmpty
    }
}

Describe "Test-MenuTerminalAvailable" -Skip:($env:OS -ne "Windows_NT") {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    It "says the terminal can be used on a console that knows escape codes" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }

        InModuleScope CliScrollMenu { Test-MenuTerminalAvailable } | Should -BeTrue
    }

    It "says no on a console that does not know escape codes" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $false }

        InModuleScope CliScrollMenu { Test-MenuTerminalAvailable } | Should -BeFalse
    }

    It "says no when the C# can not be compiled" {
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
        Mock -ModuleName CliScrollMenu Initialize-MenuTerminal { $false }

        InModuleScope CliScrollMenu { Test-MenuTerminalAvailable } | Should -BeFalse
    }
}
