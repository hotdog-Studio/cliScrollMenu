# Tests for the terminal a command runs in when Invoke-MenuCommand gives it a keyboard.
# Nothing in here starts a real program or touches a real console.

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
