# Makes ctrl+c arrive as a normal key, or puts it back to being the signal that stops
# the script. Returns how it was, so it can be put back the same way afterwards
function Set-ControlCAsInput
{
    Param(
        [bool]$Enabled
    )

    $before = [Console]::TreatControlCAsInput
    [Console]::TreatControlCAsInput = $Enabled
    $before
}
