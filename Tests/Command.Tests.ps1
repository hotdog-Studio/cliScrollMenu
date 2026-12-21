# Tests for Invoke-MenuCommand, the screen that runs a command and shows what it prints.
# In the first part the process is a fake as well as the console, so a test decides what the
# command prints and when a key gets pressed. The last part runs real commands.

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"

    # What the "user" does in each round of the loop, eg Send-Keys Wait, UpArrow, Enter.
    # Wait is a round where no key is pressed
    function Send-Keys
    {
        Param([string[]]$Keys)

        foreach ($key in $Keys)
        {
            $script:keys.Enqueue($key)
        }
    }

    # the lines the fake command prints in one round of the loop. It has finished once
    # everything that was added here has been printed
    function Add-Output
    {
        Param([string[]]$Lines)

        $script:output.Enqueue($Lines)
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

    # The 10 rows the output goes in (the window in these tests is 80 by 24), without the
    # border and the space after it
    function Get-OutputRows
    {
        Param([string]$Screen)

        foreach ($row in (Get-ScreenRows -Screen $Screen)[6..15])
        {
            $row.Substring(1, $row.Length - 2).TrimEnd() -replace '^ ', ''
        }
    }

    # the row under the frame that says what the keys do
    function Get-Hint
    {
        Param([string]$Screen)

        (Get-ScreenRows -Screen $Screen)[20]
    }
}

Describe "Invoke-MenuCommand" {
    BeforeEach {
        Import-Module $script:manifest -Force
        $global:Display = @{}

        $script:keys = New-Object System.Collections.Queue
        $script:output = New-Object System.Collections.Queue
        $script:screens = New-Object System.Collections.ArrayList
        $script:started = New-Object System.Collections.ArrayList
        $script:ctrlC = New-Object System.Collections.ArrayList
        $script:stopped = 0

        # These are the tests for a command that is run without a keyboard. The ones for a
        # command in a terminal are in Terminal.Tests.ps1
        Mock -ModuleName CliScrollMenu Test-MenuTerminalAvailable { $false }
        Mock -ModuleName CliScrollMenu Start-MenuProcess {
            $script:started.Add($Command) | Out-Null
            [pscustomobject]@{ ExitCode = 0 }
        }
        Mock -ModuleName CliScrollMenu Receive-MenuProcessOutput {
            if ($script:output.Count -gt 0) { $script:output.Dequeue() }
        }
        Mock -ModuleName CliScrollMenu Test-MenuProcessDone { $script:output.Count -eq 0 }
        Mock -ModuleName CliScrollMenu Stop-MenuProcess {
            $script:stopped++
            $script:output.Clear()
        }
        # says ctrl+c was not a key before, like a console normally has it
        Mock -ModuleName CliScrollMenu Set-ControlCAsInput {
            $script:ctrlC.Add($Enabled) | Out-Null
            $false
        }
        Mock -ModuleName CliScrollMenu Test-MenuKeyAvailable {
            # a real screen would sit and wait here forever, fail the test instead
            if ($script:keys.Count -eq 0) { throw "The test ran out of keys" }
            if ($script:keys.Peek() -eq "Wait")
            {
                $script:keys.Dequeue() | Out-Null
                return $false
            }
            $true
        }
        Mock -ModuleName CliScrollMenu Read-MenuKey { $script:keys.Dequeue() }
        Mock -ModuleName CliScrollMenu Start-Sleep { }
        Mock -ModuleName CliScrollMenu Write-MenuScreen { $script:screens.Add($Text) | Out-Null }
        Mock -ModuleName CliScrollMenu Get-WindowSize { [pscustomobject]@{ Width = 80; Height = 24 } }
        Mock -ModuleName CliScrollMenu Test-VirtualTerminal { $true }
    }

    Context "running" {
        It "starts the command that was asked for" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "ping localhost"

            $script:started | Should -Be "ping localhost"
        }

        It "takes a script block as the command" {
            Send-Keys Enter

            Invoke-MenuCommand -Command { Get-Date }

            $script:started[0].Trim() | Should -Be "Get-Date"
        }

        It "shows the output where the menu items normally are" {
            Add-Output "first line", "second line"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-OutputRows -Screen (@(Get-Frames)[-1]))
            $rows[0] | Should -Be "first line"
            $rows[1] | Should -Be "second line"
        }

        It "has the command as the title" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "ping localhost"

            (Get-ScreenRows -Screen (@(Get-Frames)[-1]))[1].Trim("*", " ") | Should -Be "ping localhost"
        }

        It "has another title when one is given" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "ping localhost" -Title "Checking the network"

            (Get-ScreenRows -Screen (@(Get-Frames)[-1]))[1].Trim("*", " ") | Should -Be "Checking the network"
        }

        It "says how to stop the command while it is running" {
            Add-Output "one"
            Add-Output "two"
            Send-Keys Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            Get-Hint -Screen (@(Get-Frames)[0]) | Should -Match "CTRL\+C to stop"
        }

        It "says how to go back when the command has finished" {
            Add-Output "one"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            Get-Hint -Screen (@(Get-Frames)[-1]) | Should -Match "Finished.*ENTER to return"
        }

        It "stays on screen until enter is pressed" {
            Add-Output "one"
            Send-Keys Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            Should -Invoke -ModuleName CliScrollMenu Read-MenuKey -Times 1 -Exactly
        }

        It "only draws when something has changed" {
            Add-Output "one"
            Send-Keys Wait, Wait, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-Frames).Count | Should -Be 1
        }

        It "ignores enter while the command is still running" {
            Add-Output "one"
            Add-Output "two"
            Add-Output "three"
            Send-Keys Enter, Wait, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $script:stopped | Should -Be 0
            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[2] | Should -Be "three"
        }

        It "says so when the command printed nothing" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[0] | Should -Be "[No output]"
        }

        It "gives the cursor back afterwards" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "x"

            $script:screens[-1] | Should -Be "$([char]27)[?25h"
        }
    }

    Context "ctrl+c" {
        It "stops the command" {
            Add-Output "one"
            Add-Output "two"
            Add-Output "three"
            Send-Keys CtrlC, Enter

            Invoke-MenuCommand -Command "x"

            $script:stopped | Should -Be 1
        }

        It "keeps the output on screen and says it was stopped" {
            Add-Output "one"
            Add-Output "two"
            Send-Keys CtrlC, Enter

            Invoke-MenuCommand -Command "x"

            $last = @(Get-Frames)[-1]
            Get-Hint -Screen $last | Should -Match "Stopped.*ENTER to return"
            @(Get-OutputRows -Screen $last)[0] | Should -Be "one"
        }

        It "leaves a command that has already finished alone" {
            Add-Output "one"
            Send-Keys Wait, CtrlC

            Invoke-MenuCommand -Command "x"

            $script:stopped | Should -Be 0
        }

        It "comes in as a key while the command runs and is put back afterwards" {
            Send-Keys Enter

            Invoke-MenuCommand -Command "x"

            $script:ctrlC | Should -Be $true, $false
        }

        It "stops the command when the screen itself gets interrupted" {
            Mock -ModuleName CliScrollMenu Read-MenuKey { throw "interrupted" }
            Add-Output "one"
            Add-Output "two"
            Send-Keys Enter

            { Invoke-MenuCommand -Command "x" } | Should -Throw "interrupted"

            $script:stopped | Should -Be 1
            $script:ctrlC | Should -Be $true, $false
        }
    }

    Context "scrolling" {
        BeforeEach {
            Add-Output (1..25 | ForEach-Object { "line $_" })
        }

        It "follows the end of the output" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-OutputRows -Screen (@(Get-Frames)[-1]))
            $rows[0] | Should -Be "line 16"
            $rows[-1] | Should -Be "line 25"
        }

        It "goes back a line with the up arrow" {
            Send-Keys UpArrow, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-OutputRows -Screen (@(Get-Frames)[-1]))
            $rows[0] | Should -Be "line 15"
            $rows[-1] | Should -Be "line 24"
        }

        It "goes back a screen with page up" {
            Send-Keys PageUp, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[0] | Should -Be "line 6"
        }

        It "goes to the first line with home" {
            Send-Keys Home, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[0] | Should -Be "line 1"
        }

        It "does not go past the first or the last line" {
            Send-Keys Home, UpArrow, PageUp, End, DownArrow, PageDown, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-OutputRows -Screen (@(Get-Frames)[-1]))
            $rows[0] | Should -Be "line 16"
            $rows[-1] | Should -Be "line 25"
        }

        It "stays where it was scrolled to when more output arrives" {
            Add-Output "line 26"
            Send-Keys UpArrow, Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = @(Get-OutputRows -Screen (@(Get-Frames)[-1]))
            $rows[0] | Should -Be "line 15"
            $rows[-1] | Should -Be "line 24"
        }

        It "follows the output again after end" {
            Add-Output "line 26"
            Send-Keys Home, End, Wait, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[-1] | Should -Be "line 26"
        }

        It "says which lines are on screen" {
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            (Get-ScreenRows -Screen (@(Get-Frames)[-1]))[21] | Should -Be "Lines 16 to 25 of 25"
        }
    }

    Context "what gets shown" {
        It "cuts lines that are too long for the frame" {
            Add-Output ("long " * 40)
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            $rows = Get-ScreenRows -Screen (@(Get-Frames)[-1])
            $rows[0..19] | ForEach-Object { $_.Length | Should -Be 80 }
            $rows[6] | Should -Match "\.\.\. \*$"
        }

        It "takes colour codes out of the output" {
            $esc = [char]27
            Add-Output "$esc[31mred$esc[0m text"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[0] | Should -Be "red text"
        }

        It "shows a tab as spaces" {
            Add-Output "a`tb"
            Send-Keys Wait, Enter

            Invoke-MenuCommand -Command "x"

            @(Get-OutputRows -Screen (@(Get-Frames)[-1]))[0] | Should -Be "a    b"
        }
    }

    Context "what comes back" {
        It "returns nothing" {
            Add-Output "one"
            Send-Keys Wait, Enter

            $result = Invoke-MenuCommand -Command "x"

            $result | Should -BeNullOrEmpty
        }

        It "returns the output and the exit code with -PassThru" {
            Add-Output "one", "two"
            Send-Keys Wait, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $result.Output | Should -Be "one", "two"
            $result.ExitCode | Should -Be 0
            $result.Stopped | Should -BeFalse
        }

        It "says it was stopped with -PassThru" {
            Add-Output "one"
            Add-Output "two"
            Send-Keys CtrlC, Enter

            $result = Invoke-MenuCommand -Command "x" -PassThru

            $result.Stopped | Should -BeTrue
        }
    }
}

Describe "Running a real command" -Skip:($env:OS -ne "Windows_NT") {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    It "collects what the command prints and its exit code" {
        InModuleScope CliScrollMenu {
            $runner = Start-MenuProcess -Command "'one'; 'two'; cmd /c exit 3"

            $lines = @()
            $watch = [System.Diagnostics.Stopwatch]::StartNew()
            while (-not (Test-MenuProcessDone -Runner $runner) -and $watch.Elapsed.TotalSeconds -lt 60)
            {
                $lines += @(Receive-MenuProcessOutput -Runner $runner)
                Start-Sleep -Milliseconds 50
            }
            $lines += @(Receive-MenuProcessOutput -Runner $runner)

            $lines | Should -Be "one", "two"
            $runner.ExitCode | Should -Be 3
        }
    }

    It "collects what gets written as an error as well" {
        InModuleScope CliScrollMenu {
            $runner = Start-MenuProcess -Command "[Console]::Error.WriteLine('oops')"

            $lines = @()
            $watch = [System.Diagnostics.Stopwatch]::StartNew()
            while (-not (Test-MenuProcessDone -Runner $runner) -and $watch.Elapsed.TotalSeconds -lt 60)
            {
                $lines += @(Receive-MenuProcessOutput -Runner $runner)
                Start-Sleep -Milliseconds 50
            }
            $lines += @(Receive-MenuProcessOutput -Runner $runner)

            $lines | Should -Contain "oops"
        }
    }

    It "stops a command that is still running, and the program it started" {
        InModuleScope CliScrollMenu {
            $runner = Start-MenuProcess -Command "ping -n 120 127.0.0.1"
            try
            {
                # wait for ping to say something, then it is certain that it runs
                $lines = @()
                $watch = [System.Diagnostics.Stopwatch]::StartNew()
                while ($lines.Count -eq 0 -and $watch.Elapsed.TotalSeconds -lt 60)
                {
                    $lines += @(Receive-MenuProcessOutput -Runner $runner)
                    Start-Sleep -Milliseconds 50
                }
                $ping = @(Get-CimInstance -ClassName Win32_Process -Filter "ParentProcessId = $($runner.Process.Id) AND Name = 'PING.EXE'")
                $ping.Count | Should -Be 1

                Stop-MenuProcess -Runner $runner

                $runner.Process.HasExited | Should -BeTrue
                $watch.Restart()
                while ((Get-Process -Id $ping[0].ProcessId -ErrorAction SilentlyContinue) -and $watch.Elapsed.TotalSeconds -lt 10)
                {
                    Start-Sleep -Milliseconds 100
                }
                Get-Process -Id $ping[0].ProcessId -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
            }
            finally
            {
                # dont leave a ping behind when one of the checks above fails
                if (-not $runner.Process.HasExited) { $runner.Process.Kill() }
            }
        }
    }
}
