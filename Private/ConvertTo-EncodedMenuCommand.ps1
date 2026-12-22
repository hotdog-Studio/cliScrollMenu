# Makes the script that the PowerShell that runs a command gets, and encodes it so quotes
# in the command dont have to survive a command line. What comes back goes after
# -EncodedCommand
function ConvertTo-EncodedMenuCommand
{
    Param(
        [string]$Command
    )

    # PowerShell on its own only ever exits with 0 or 1, so pass on the exit code of the
    # last program the command ran
    $script = @"
`$ProgressPreference = 'SilentlyContinue'
& { $Command }
`$worked = `$?
if (`$null -ne `$LASTEXITCODE) { exit `$LASTEXITCODE }
if (-not `$worked) { exit 1 }
"@

    [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($script))
}
