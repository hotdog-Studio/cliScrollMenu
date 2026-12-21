# True when a command can be given a terminal of its own inside the menu. That takes
# Windows 10 version 1809 or later (the ones before it have no pseudo console), a console
# that understands escape codes, and the C# of the terminal has to compile
function Test-MenuTerminalAvailable
{
    if ($env:OS -ne "Windows_NT") { return $false }
    if ([Environment]::OSVersion.Version.Build -lt 17763) { return $false }
    if (-not (Test-VirtualTerminal)) { return $false }

    Initialize-MenuTerminal
}
