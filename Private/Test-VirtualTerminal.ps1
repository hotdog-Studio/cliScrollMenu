# True when the console understands escape codes, which is what the colours and the
# cursor moves are done with
function Test-VirtualTerminal
{
    [bool]$Host.UI.SupportsVirtualTerminal
}
