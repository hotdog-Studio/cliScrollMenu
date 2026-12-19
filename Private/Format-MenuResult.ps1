# The text for the row under the menu that shows what the last action returned
function Format-MenuResult
{
    Param(
        $Result
    )

    if ($null -eq $Result) { return "" }
    # go back, main menu and exit are for the menus to deal with, not something to show
    if (Get-MenuNavigation -Result $Result) { return "" }

    if ($Result -is [System.Management.Automation.ErrorRecord])
    {
        $label = "ERROR"
        $text = $Result.Exception.Message
    }
    else
    {
        $label = "DONE"
        # "$_" and not -join on its own, a pscustomobject turns into nothing that way
        $text = (@($Result) | ForEach-Object { "$_" }) -join ", "
    }

    # a line break in here would push the rest of the screen down, keep it on one row
    $text = ($text -replace '\s+', ' ').Trim()
    if ($text.Length -eq 0) { return "" }

    "$label=>[$text]"
}
