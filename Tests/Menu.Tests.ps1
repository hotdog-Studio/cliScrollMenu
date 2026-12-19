# Tests for building menus: New-Menu, New-MenuItem, Add-MenuItem and the rest of the
# functions that dont draw anything. Run everything with: Invoke-Pester -Path .\Tests

BeforeAll {
    $script:manifest = Join-Path $PSScriptRoot "..\CliScrollMenu.psd1"
}

Describe "New-Menu" {
    BeforeEach {
        # -Force gives every test a fresh module with no menus in it
        Import-Module $script:manifest -Force
    }

    It "makes the first menu the main menu" {
        $menu = New-Menu -Name Main -DisplayName "Main Menu"

        $menu.IsMainMenu | Should -BeTrue
        (Get-Menu -MainMenu).Name | Should -Be "Main"
    }

    It "does not make the second menu a main menu" {
        New-Menu -Name Main | Out-Null
        $sub = New-Menu -Name Sub

        $sub.IsMainMenu | Should -BeFalse
    }

    It "refuses a second menu with the same name" {
        New-Menu -Name Main | Out-Null
        New-Menu -Name Main -ErrorVariable err -ErrorAction SilentlyContinue | Out-Null

        $err.Count | Should -BeGreaterThan 0
        @(Get-Menu).Count | Should -Be 1
    }

    It "refuses a second main menu without stopping the script that asked for it" {
        New-Menu -Name Main -IsMainMenu | Out-Null

        $reached = @()
        foreach ($name in "A", "B")
        {
            New-Menu -Name $name -IsMainMenu -ErrorAction SilentlyContinue | Out-Null
            $reached += $name
        }

        $reached | Should -Be @("A", "B")
        @(Get-Menu).Count | Should -Be 1
    }
}

Describe "New-MenuItem" {
    BeforeEach {
        Import-Module $script:manifest -Force
        $script:main = New-Menu -Name Main
    }

    It "asks for confirmation unless DisableConfirm is used" {
        (New-MenuItem -Name A).ConfirmBeforeInvoke | Should -BeTrue
        (New-MenuItem -Name B -DisableConfirm).ConfirmBeforeInvoke | Should -BeFalse
    }

    It "adds the item to the menu it was piped" {
        $script:main | New-MenuItem -Name A -DisplayName "Item A" | Out-Null

        (Get-MenuItem -MenuName Main).Name | Should -Be "A"
    }

    It "adds the item to the menu given with -MenuName" {
        New-MenuItem -Name A -MenuName Main | Out-Null

        (Get-MenuItem -MenuName Main).Name | Should -Be "A"
    }

    It "gives an error when -MenuName is not a menu" {
        $item = New-MenuItem -Name A -MenuName Mian -ErrorVariable err -ErrorAction SilentlyContinue

        $err.Count | Should -BeGreaterThan 0
        $item | Should -BeNullOrEmpty
    }

    It "does not add to some other menu when it is piped something that is not a menu" {
        New-Menu -Name Second | Out-Null
        $notAMenu = New-MenuItem -Name Loose

        $notAMenu | New-MenuItem -Name A -ErrorVariable err -ErrorAction SilentlyContinue | Out-Null

        $err.Count | Should -BeGreaterThan 0
        @(Get-MenuItem -MenuName Second).Count | Should -Be 0
    }
}

Describe "Add-MenuItem" {
    BeforeEach {
        Import-Module $script:manifest -Force
        New-Menu -Name Main | Out-Null
    }

    It "adds an item to a menu" {
        New-MenuItem -Name A | Add-MenuItem -Menu Main

        (Get-MenuItem -MenuName Main).Name | Should -Be "A"
    }

    It "gives an error when the menu does not exist" {
        New-MenuItem -Name A | Add-MenuItem -Menu Mian -ErrorVariable err -ErrorAction SilentlyContinue

        $err.Count | Should -BeGreaterThan 0
    }

    It "does not add a second item with the same name" {
        New-MenuItem -Name A | Add-MenuItem -Menu Main
        New-MenuItem -Name A | Add-MenuItem -Menu Main -ErrorVariable err -ErrorAction SilentlyContinue

        $err.Count | Should -BeGreaterThan 0
        @(Get-MenuItem -MenuName Main).Count | Should -Be 1
    }

    It "lets items without a name sit next to each other" {
        New-MenuItem -DisplayName "First" | Add-MenuItem -Menu Main
        New-MenuItem -DisplayName "Second" | Add-MenuItem -Menu Main -ErrorVariable err -ErrorAction SilentlyContinue

        $err.Count | Should -Be 0
        @(Get-MenuItem -MenuName Main).Count | Should -Be 2
    }
}

Describe "Get-Menu" {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    It "finds a menu whose name has wildcard characters in it" {
        New-Menu -Name "C:\temp\[backup]" | Out-Null

        (Get-Menu -Name "C:\temp\[backup]").Name | Should -Be "C:\temp\[backup]"
    }

    It "still takes a wildcard" {
        "MainOne", "MainTwo", "Other" | ForEach-Object { New-Menu -Name $_ | Out-Null }

        @(Get-Menu -Name "Main*").Count | Should -Be 2
    }
}

Describe "Get-MenuItem" {
    BeforeEach {
        Import-Module $script:manifest -Force
        New-Menu -Name Main | New-MenuItem -Name A | Out-Null
        New-Menu -Name Sub | New-MenuItem -Name B | Out-Null
    }

    It "gets the items of one menu" {
        (Get-MenuItem -MenuName Sub).Name | Should -Be "B"
    }

    It "gets the items of more than one menu" {
        (Get-MenuItem -MenuName Main, Sub).Name | Should -Be @("A", "B")
    }
}

Describe "Remove-MenuItem" {
    BeforeEach {
        Import-Module $script:manifest -Force
        New-Menu -Name Main | New-MenuItem -Name A | Out-Null
        New-MenuItem -Name B -MenuName Main | Out-Null
    }

    It "takes the item out of the menu" {
        Remove-MenuItem -MenuName Main -ItemName A

        (Get-MenuItem -MenuName Main).Name | Should -Be "B"
    }

    It "warns when the item is not there" {
        Remove-MenuItem -MenuName Main -ItemName Nope -WarningVariable warn -WarningAction SilentlyContinue

        $warn.Count | Should -BeGreaterThan 0
        @(Get-MenuItem -MenuName Main).Count | Should -Be 2
    }
}

Describe "Built in menu items" {
    BeforeEach {
        Import-Module $script:manifest -Force
        New-Menu -Name Main | Out-Null
    }

    It "lists the built in items" {
        (Get-BuiltInMenuItems).Key | Should -Be @("Exit", "GoToMainMenu", "GoToParent", "PSVersion", "Timestamp")
    }

    It "Get-BuiltInMenuItem gives back a menu item that can be added to a menu" {
        $item = Get-BuiltInMenuItem -Item Exit

        $item.Name | Should -Be "BuiltIn_Exit"
        $item.ConfirmBeforeInvoke | Should -BeFalse
    }

    It "Add-BuiltInMenuItem adds it to the menu" {
        Add-BuiltInMenuItem -MenuName Main -Item GoToParent

        (Get-MenuItem -MenuName Main).DisplayName | Should -Be "Go Back"
    }
}

Describe "Set-MenuOption" {
    BeforeEach {
        Import-Module $script:manifest -Force
    }

    It "only changes the options it was given" {
        Set-MenuOption -Heading "My Tool" -SubHeading "v1"
        Set-MenuOption -MenuFillChar "#"

        $options = Get-MenuOption
        $options.Heading | Should -Be "My Tool"
        $options.SubHeading | Should -Be "v1"
        $options.MenuFillChar | Should -Be "#"
        $options.MaxWidth | Should -Be 80
    }

    It "can be used with -Verbose" {
        $Error.Clear()
        Set-MenuOption -Heading "My Tool" -Verbose 4>$null

        $Error.Count | Should -Be 0
        (Get-MenuOption).Heading | Should -Be "My Tool"
    }

    It "does not take a fill character that is more than one character" {
        { Set-MenuOption -MenuFillChar "##" } | Should -Throw
    }
}
