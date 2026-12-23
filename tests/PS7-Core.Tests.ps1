<#
    Pester 5 suite for PS7-Core, non-interactive.

    Complements (without replacing) the homemade scripts in this folder. Does NOT
    require PwshSpectreConsole: only the Native backend is exercised here.

        Invoke-Pester -Path ./tests -Output Detailed
#>

#Requires -Version 7.0

BeforeDiscovery {
    $script:Root = Split-Path -Parent $PSScriptRoot
    $script:Manifests = @(
        'PS7-Core/PS7-Core.psd1'
        'PS7-Core/PS7-Core.Runtime/PS7-Core.Runtime.psd1'
        'PS7-Core/PS7-Core.UI/PS7-Core.UI.psd1'
        'PS7-Core/PS7-Core.Crypto/PS7-Core.Crypto.psd1'
    ) | ForEach-Object { @{ Path = Join-Path $script:Root $_ } }

    $script:Exports = @(
        'Assert-PowerShell7', 'Initialize-Logging', 'Write-Log', 'Get-LogContext',
        'Initialize-EnhancedUI', 'Get-UIContext', 'Write-StatusMessage',
        'Write-ProgressBar', 'Start-ProgressScope', 'Write-Header', 'Write-Summary',
        'Read-Selection', 'Read-FolderSelection', 'Read-Confirmation',
        'Read-TextInput', 'Start-Spinner',
        'Get-FileHashExtended', 'Get-StringHash', 'Test-FileIntegrity'
    ) | ForEach-Object { @{ Name = $_ } }
}

BeforeAll {
    $script:Root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $script:Root 'PS7-Core/PS7-Core.psd1') -Force

    # Public reference vectors (FIPS 180-2 / RFC 1321) for 'abc'.
    $script:AbcSha256 = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
    $script:AbcSha1 = 'a9993e364706816aba3e25717850c26c9cd0d89d'
    $script:AbcMd5 = '900150983cd24fb0d6963f7d28e17f72'
}

AfterAll {
    Remove-Module PS7-Core -Force -ErrorAction SilentlyContinue
}

Describe 'Manifests' {
    It '<Path> is valid' -TestCases $script:Manifests {
        $m = Test-ModuleManifest -Path $Path -ErrorAction Stop
        $m.PowerShellVersion | Should -Be ([version]'7.0')
        $m.CompatiblePSEditions | Should -Be @('Core')
        $m.LicenseUri | Should -Not -BeNullOrEmpty
        $m.ProjectUri | Should -Not -BeNullOrEmpty
    }
}

Describe 'Module import' {
    It 'loads PS7-Core' {
        Get-Module PS7-Core | Should -Not -BeNullOrEmpty
    }

    It 'exports <Name>' -TestCases $script:Exports {
        Get-Command -Module PS7-Core -Name $Name -ErrorAction SilentlyContinue |
            Should -Not -BeNullOrEmpty
    }

    It 'Assert-PowerShell7 does not throw under PS7' {
        { Assert-PowerShell7 } | Should -Not -Throw
    }
}

Describe 'PS7-Core.Crypto' {
    BeforeAll {
        $script:AbcFile = Join-Path $TestDrive 'abc.txt'
        [System.IO.File]::WriteAllBytes($script:AbcFile, [System.Text.Encoding]::ASCII.GetBytes('abc'))
        $script:BracketFile = Join-Path $TestDrive 'copy[1].txt'
        [System.IO.File]::WriteAllBytes($script:BracketFile, [System.Text.Encoding]::ASCII.GetBytes('abc'))
    }

    It 'Get-StringHash SHA256' { Get-StringHash -String 'abc' | Should -Be $script:AbcSha256 }
    It 'Get-StringHash SHA1' { Get-StringHash -String 'abc' -Algorithm SHA1 | Should -Be $script:AbcSha1 }
    It 'Get-StringHash MD5' { Get-StringHash -String 'abc' -Algorithm MD5 | Should -Be $script:AbcMd5 }
    It 'Get-StringHash -UpperCase' {
        Get-StringHash -String 'abc' -UpperCase | Should -BeExactly $script:AbcSha256.ToUpper()
    }
    It 'Get-FileHashExtended SHA256' { Get-FileHashExtended -Path $script:AbcFile | Should -Be $script:AbcSha256 }
    It 'Get-FileHashExtended resolves brackets literally' {
        Get-FileHashExtended -Path $script:BracketFile | Should -Be $script:AbcSha256
    }
    It 'Test-FileIntegrity accepts the correct hash' {
        Test-FileIntegrity -Path $script:AbcFile -ExpectedHash $script:AbcSha256 | Should -BeTrue
    }
    It 'Test-FileIntegrity rejects a wrong hash' {
        Test-FileIntegrity -Path $script:AbcFile -ExpectedHash ('0' * 64) -WarningAction SilentlyContinue |
            Should -BeFalse
    }
}

Describe 'PS7-Core.UI (Native backend)' {
    BeforeAll {
        $script:Ctx = Initialize-EnhancedUI -Backend Native
    }

    It 'selects the Native backend' {
        $script:Ctx.Backend | Should -Be 'Native'
        (Get-UIContext).Backend | Should -Be 'Native'
        (Get-UIContext).Initialized | Should -BeTrue
    }

    It 'Write-StatusMessage <Type> does not throw' -TestCases @(
        @{ Type = 'Info' }, @{ Type = 'Success' }, @{ Type = 'Warning' },
        @{ Type = 'Error' }, @{ Type = 'Skipped' }, @{ Type = 'Debug' }
    ) {
        { Write-StatusMessage -Message 'test' -Type $Type 6>$null } | Should -Not -Throw
    }

    It 'Write-StatusMessage accepts $null without prompting' {
        { Write-StatusMessage -Message $null 6>$null } | Should -Not -Throw
    }

    It 'Write-Header does not throw' {
        { Write-Header -Title 'Title' 6>$null } | Should -Not -Throw
    }
}
