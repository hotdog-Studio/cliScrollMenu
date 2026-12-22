# Loads the C# the terminal is made of, which is the .cs files in this folder. They get
# compiled the first time a command needs them and not when the module is imported, so a
# script that never runs a command does not have to wait for it.
#
# False when they cant be compiled (constrained language mode for example). The command
# is then run without a terminal
function Initialize-MenuTerminal
{
    if ($null -ne $script:MenuTerminalReady) { return $script:MenuTerminalReady }

    $script:MenuTerminalReady = $false
    try
    {
        # the types are still there when the module was imported before in this session
        if (-not ("CliScrollMenu.TerminalScreen" -as [type]))
        {
            $folder = Join-Path -Path $MyInvocation.MyCommand.Module.ModuleBase -ChildPath Private
            $files = (Get-ChildItem -Path $folder -Filter *.cs).FullName
            # a warning from a newer compiler is no reason to go without the terminal
            Add-Type -Path $files -IgnoreWarnings -WarningAction SilentlyContinue -ErrorAction Stop
        }
        $script:MenuTerminalReady = $true
    }
    catch
    {
        Write-Verbose -Message "The terminal can not be used: $_"
    }

    $script:MenuTerminalReady
}
