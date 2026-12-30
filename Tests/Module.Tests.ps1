# Checks on the module itself rather than what it does: the manifest, what gets exported
# and the files that make it up.

BeforeAll {
    $script:root = Join-Path $PSScriptRoot ".."
    $script:manifest = Join-Path $script:root "CliScrollMenu.psd1"
}

Describe "The module" {
    AfterEach {
        # dont leave a footer behind for the other tests
        $global:Display = @{}
    }

    It "has a manifest that loads" {
        (Test-ModuleManifest -Path $script:manifest).Name | Should -Be "CliScrollMenu"
    }

    It "needs PowerShell 5.1" {
        (Test-ModuleManifest -Path $script:manifest).PowerShellVersion | Should -Be "5.1"
    }

    It "links to its product page, and to the licence and the releases on GitHub" {
        # the PowerShell Gallery shows these on the page of the module
        $module = Test-ModuleManifest -Path $script:manifest

        $module.ProjectUri.AbsoluteUri | Should -Be "https://hotdog.studio/projects/cli-scroll-menu"
        $module.LicenseUri.AbsoluteUri | Should -Be "https://github.com/hotdog-Studio/cliScrollMenu/blob/main/LICENSE"
        $module.ReleaseNotes | Should -Be "https://github.com/hotdog-Studio/cliScrollMenu/releases"
    }

    It "exports a function for every file in Functions and nothing else" {
        Import-Module $script:manifest -Force

        $files = (Get-ChildItem -Path (Join-Path $script:root "Functions") -Filter *.ps1).BaseName | Sort-Object
        $exported = (Get-Command -Module CliScrollMenu).Name | Sort-Object

        $exported | Should -Be $files
    }

    It "keeps the functions in Private to itself" {
        Import-Module $script:manifest -Force

        $private = (Get-ChildItem -Path (Join-Path $script:root "Private") -Filter *.ps1).BaseName
        $exported = (Get-Command -Module CliScrollMenu).Name

        $private.Count | Should -BeGreaterThan 0
        $private | Where-Object { $exported -contains $_ } | Should -BeNullOrEmpty
    }

    It "leaves a Display hashtable that was made before the import alone" {
        # an installed module only gets loaded at the first command of it that is used,
        # and a script can have filled in its footer before that
        $global:Display = @{ Selected = "mine" }

        Import-Module $script:manifest -Force

        $global:Display.Selected | Should -Be "mine"
    }

    It "makes an empty Display hashtable when there is none" {
        Remove-Variable -Name Display -Scope Global -ErrorAction SilentlyContinue

        Import-Module $script:manifest -Force

        $global:Display -is [hashtable] | Should -BeTrue
        $global:Display.Count | Should -Be 0
    }

    It "only has plain ASCII in the code" {
        # Windows PowerShell 5.1 reads a file with no BOM as ANSI, so anything that is not
        # ASCII comes out as different characters there than it does on PowerShell 7
        $files = @(Get-Item -Path (Join-Path $script:root "CliScrollMenu.psm1"))
        $files += Get-ChildItem -Path (Join-Path $script:root "Functions"), (Join-Path $script:root "Private") -Filter *.ps1
        # the C# of the terminal gets compiled by the same PowerShell, from files without a BOM
        $files += Get-ChildItem -Path (Join-Path $script:root "Private") -Filter *.cs

        foreach ($file in $files)
        {
            $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
            # a BOM at the start is fine, with one of those 5.1 does read the file as UTF8
            if ($bytes.Count -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191)
            {
                $bytes = $bytes[3..($bytes.Count - 1)]
            }

            $notAscii = @($bytes | Where-Object { $_ -gt 127 })
            $notAscii.Count | Should -Be 0 -Because "$($file.Name) should not have special characters in it"
        }
    }

    It "compiles nothing when it is imported" {
        # The C# of the terminal takes a moment to compile, and a script that never runs a
        # command should not have to wait for it. This needs a PowerShell of its own, a type
        # that was loaded once in this one stays
        $command = "Import-Module '$($script:manifest.Replace("'", "''"))'; [bool]('CliScrollMenu.TerminalScreen' -as [type])"
        $loaded = & (Get-Process -Id $PID).Path -NoProfile -Command $command

        "$loaded" | Should -Be "False"
    }
}
