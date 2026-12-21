# Turns a key into what a terminal sends to the program for it. For most keys that is
# the character, for the arrows, the function keys and such it is an escape code.
# Empty when the key sends nothing
function ConvertTo-TerminalKey
{
    Param(
        [System.ConsoleKeyInfo]$Key
    )

    $esc = [string][char]27
    $name = [string]$Key.Key
    $shift = [bool]($Key.Modifiers -band [ConsoleModifiers]::Shift)
    $alt = [bool]($Key.Modifiers -band [ConsoleModifiers]::Alt)
    $control = [bool]($Key.Modifiers -band [ConsoleModifiers]::Control)
    # how an escape code says what was held down: 1, plus 1 for shift, 2 for alt and
    # 4 for ctrl. It is left out of the code when nothing was
    $held = 1 + [int]$shift + 2 * [int]$alt + 4 * [int]$control

    # the keys with a code that ends in a letter
    $letters = @{
        UpArrow = "A"; DownArrow = "B"; RightArrow = "C"; LeftArrow = "D"; Home = "H"; End = "F"
        F1 = "P"; F2 = "Q"; F3 = "R"; F4 = "S"
    }
    # and the ones with a code that is a number
    $numbers = @{
        Insert = 2; Delete = 3; PageUp = 5; PageDown = 6
        F5 = 15; F6 = 17; F7 = 18; F8 = 19; F9 = 20; F10 = 21; F11 = 23; F12 = 24
    }

    if ($letters.ContainsKey($name))
    {
        if ($held -gt 1) { return "$esc[1;$held$($letters[$name])" }
        # F1 to F4 are older than the other function keys and start differently
        if ($name -like "F?") { return "${esc}O$($letters[$name])" }
        return "$esc[$($letters[$name])"
    }
    if ($numbers.ContainsKey($name))
    {
        if ($held -gt 1) { return "$esc[$($numbers[$name]);$held~" }
        return "$esc[$($numbers[$name])~"
    }
    if ($name -eq "Tab" -and $shift) { return "$esc[Z" }

    # A character that came with ctrl and alt both down was typed with AltGr, which
    # Windows reports as those two. It is just that character
    if ($control -and $alt -and [int]$Key.KeyChar -ne 0) { return [string]$Key.KeyChar }

    if ($name -eq "Backspace")
    {
        # a terminal has these two the other way round from the Windows console
        $text = if ($control) { [string][char]8 } else { [string][char]127 }
    }
    elseif ($name -eq "Spacebar" -and $control)
    {
        $text = [string][char]0
    }
    elseif ([int]$Key.KeyChar -ne 0)
    {
        # ctrl with a letter is in here too, Windows already made it the character
        # the program expects (ctrl+c is character 3)
        $text = [string]$Key.KeyChar
    }
    else
    {
        return ""
    }

    # alt makes a key send an escape character first
    if ($alt) { return $esc + $text }
    $text
}
