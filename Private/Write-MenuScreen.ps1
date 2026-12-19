# Everything the menu draws goes through here, a whole frame at a time
function Write-MenuScreen
{
    Param(
        [string]$Text
    )

    if (Test-VirtualTerminal)
    {
        Write-Host -Object $Text -NoNewline
        return
    }

    # A console that does not know escape codes. Take them out and draw from a cleared
    # screen instead, it flickers and has no colours but the menu can be used
    $plain = $Text -replace "$([char]27)\[[0-9;?]*[a-zA-Z]", ""
    if ($plain.Length -gt 0)
    {
        Clear-Host
        Write-Host -Object $plain
    }
}
