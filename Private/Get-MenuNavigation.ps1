# Checks if what an action returned is one of the built in Go Back, Go to Main Menu or
# Exit items. Returns back, main or exit for those and nothing for any other result
function Get-MenuNavigation
{
    Param(
        $Result
    )

    if ($null -eq $Result -or $Result -is [array]) { return }

    if ($Result.menu -in "back", "main", "exit") { return "$($Result.menu)" }
}
