# True when a key has been pressed, so Read-MenuKey will not have to wait for one
function Test-MenuKeyAvailable
{
    [Console]::KeyAvailable
}
