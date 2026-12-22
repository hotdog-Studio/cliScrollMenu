# Waits for a key and returns it as a [ConsoleKey] (UpArrow, Enter, Escape...)
# The virtual key codes are the same numbers as the ConsoleKey names
#
# With -AllowCtrlC ctrl+c comes back as "CtrlC". It only arrives as a key while
# Set-ControlCAsInput has it switched on, the rest of the time ctrl+c stops the script
#
# With -KeyInfo the whole key comes back as a [ConsoleKeyInfo], which also has the
# character of the key and what was held down with it
function Read-MenuKey
{
    Param(
        [switch]$AllowCtrlC,
        [switch]$KeyInfo
    )

    if ($KeyInfo) { return [Console]::ReadKey($true) }

    if ($AllowCtrlC)
    {
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq "C" -and ($key.Modifiers -band [ConsoleModifiers]::Control)) { return "CtrlC" }
        return $key.Key
    }

    $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    [ConsoleKey]$key.VirtualKeyCode
}
