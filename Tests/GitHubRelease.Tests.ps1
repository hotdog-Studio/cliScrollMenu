# Tests for Scripts\github-release.ps1, the script Jenkins runs to make the GitHub release of a tag.
# GitHub is a fake here: Invoke-RestMethod is mocked, so a test decides what is on GitHub
# already and can look at what the script sends.

BeforeAll {
    $script:release = Join-Path $PSScriptRoot "..\Scripts\github-release.ps1"

    # an error like the one Invoke-RestMethod gives when GitHub answers with that status
    function New-HttpError
    {
        Param([int]$Status)

        $exception = New-Object System.Exception "The remote server returned an error: ($Status)"
        $exception | Add-Member -NotePropertyName Response -NotePropertyValue ([pscustomobject]@{ StatusCode = $Status })
        $exception
    }

    # a release the way GitHub describes one, with or without the package on it
    function New-Release
    {
        Param([string[]]$Assets)

        [pscustomobject]@{
            id = 7
            html_url = "https://github.test/releases/tag/v9.9.9"
            upload_url = "https://uploads.github.test/releases/7/assets{?name,label}"
            assets = @($Assets | ForEach-Object { [pscustomobject]@{ name = $_ } })
        }
    }

    function Invoke-Release
    {
        & $script:release -Version 9.9.9 -Token "secret-token" -Package $script:package
    }

    # what the script sent that changes something on GitHub
    function Get-Posts
    {
        @($script:github.Sent | Where-Object { $_.Method -eq "Post" })
    }
}

Describe "github-release.ps1" {
    BeforeEach {
        $script:package = Join-Path $TestDrive "CliScrollMenu.9.9.9.nupkg"
        Set-Content -Path $script:package -Value "not a real package"

        # What is on GitHub: is the tag there, and the release when there is one.
        # Refuse is the status GitHub gives to anything that would change something
        $script:github = @{
            HasTag = $true
            Release = $null
            Refuse = 0
            Sent = New-Object System.Collections.ArrayList
        }
        $global:LASTEXITCODE = 0

        # the mock runs inside the script, where $script: is the scope of that script and
        # not the one of this file. So it reads $github without it
        Mock Invoke-RestMethod {
            $null = $github.Sent.Add([pscustomobject]@{ Method = "$Method"; Uri = "$Uri"; Body = $Body; InFile = $InFile })

            if ("$Method" -eq "Post")
            {
                if ($github.Refuse) { throw (New-HttpError -Status $github.Refuse) }
                if ("$Uri" -like "*/releases") { return (New-Release) }
                return [pscustomobject]@{ name = "CliScrollMenu.9.9.9.nupkg" }
            }
            if ("$Uri" -like "*/git/ref/tags/v9.9.9")
            {
                if (-not $github.HasTag) { throw (New-HttpError -Status 404) }
                return [pscustomobject]@{ ref = "refs/tags/v9.9.9" }
            }
            if ("$Uri" -like "*/releases/tags/v9.9.9")
            {
                if (-not $github.Release) { throw (New-HttpError -Status 404) }
                return $github.Release
            }
            throw "the script asked for something the fake GitHub does not have: $Uri"
        }
    }

    It "makes the release of the tag with a link to that version on the Gallery" {
        Invoke-Release

        $made = @(Get-Posts | Where-Object { $_.Uri -like "*/releases" })
        $made.Count | Should -Be 1
        $made[0].Uri | Should -Be "https://api.github.com/repos/hotdog-Studio/cliScrollMenu/releases"

        $body = $made[0].Body | ConvertFrom-Json
        $body.tag_name | Should -Be "v9.9.9"
        $body.body | Should -Match "powershellgallery\.com/packages/CliScrollMenu/9\.9\.9"
    }

    It "adds the package to the release as a download" {
        Invoke-Release

        $upload = @(Get-Posts | Where-Object { $_.InFile })
        $upload.Count | Should -Be 1
        $upload[0].Uri | Should -Be "https://uploads.github.test/releases/7/assets?name=CliScrollMenu.9.9.9.nupkg"
        $upload[0].InFile | Should -Be $script:package
    }

    It "does not make a release when the tag is not on GitHub" {
        # GitHub makes a tag that is not there, and a tag is what the next version gets counted from
        $script:github.HasTag = $false

        { Invoke-Release } | Should -Throw "*v9.9.9*"

        Get-Posts | Should -BeNullOrEmpty
    }

    It "leaves a release that is already there as it is" {
        $script:github.Release = New-Release -Assets "CliScrollMenu.9.9.9.nupkg"

        Invoke-Release

        Get-Posts | Should -BeNullOrEmpty
    }

    It "adds the package to a release that is there without it" {
        $script:github.Release = New-Release

        Invoke-Release

        $posts = @(Get-Posts)
        $posts.Count | Should -Be 1
        $posts[0].InFile | Should -Be $script:package
    }

    It "ends with exit code 3 when GitHub refuses the token" {
        $script:github.Refuse = 403

        Invoke-Release

        $LASTEXITCODE | Should -Be 3
    }

    It "does not print the token" {
        $printed = Invoke-Release *>&1 | Out-String

        $printed | Should -Match "GitHub release v9\.9\.9"
        $printed | Should -Not -Match "secret-token"
    }
}
