# Waits for a key and returns it as a [ConsoleKey] (UpArrow, Enter, Escape...)
# The virtual key codes are the same numbers as the ConsoleKey names
function Read-MenuKey
{
    $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    [ConsoleKey]$key.VirtualKeyCode
}
