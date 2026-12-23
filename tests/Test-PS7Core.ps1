<#
.SYNOPSIS
    Automated tests for PS7-Core.Runtime, PS7-Core.UI and PS7-Core.Crypto.

.DESCRIPTION
    Checks that the following work correctly:
      1. Assert-PowerShell7 — no-op under PS7+, error under a lower version.
      2. Initialize-EnhancedUI / Write-StatusMessage / Write-Header /
         Write-ProgressBar — Spectre.Console provider, colored output.
      3. Get-FileHashExtended / Get-StringHash / Test-FileIntegrity — compared
         with public reference vectors, not with a second run of the code.

    PwshSpectreConsole is required and no longer auto-installed by the scripts;
    -AutoInstallSpectre installs the module for the test if it is missing.

.PARAMETER AutoInstallSpectre
    Installs PwshSpectreConsole if missing, before running the UI tests.

.PARAMETER OnlyRuntime
    Runs only the PS7-Core.Runtime tests.

.PARAMETER OnlyUI
    Runs only the PS7-Core.UI tests.

.EXAMPLE
    .\Test-PS7-Core.ps1
    Runs all the tests.

.EXAMPLE
    .\Test-PS7-Core.ps1 -OnlyRuntime
    Tests of the PS7 guard only.
#>

#Requires -Version 7.0

[CmdletBinding()]
param (
    [switch]$AutoInstallSpectre,
    [switch]$OnlyRuntime,
    [switch]$OnlyUI,

    # UI backend to test. 'Native' forces the dependency-free backend even on a
    # machine that has Spectre: this is how the native path is covered.
    [ValidateSet('Auto', 'Spectre', 'Native')]
    [string]$Backend = 'Auto'
)

$ErrorActionPreference = 'Continue'

#region Test framework
################################################################################

$script:TestStats = @{ Pass = 0; Fail = 0; Skip = 0 }
$script:TestFailures = @()

function Write-TestHeader {
    param([string]$Title)
    Write-Host ""
    Write-Host ("=" * 72) -ForegroundColor Cyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ("=" * 72) -ForegroundColor Cyan
}

function Test-Case {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][scriptblock]$Body
    )
    Write-Host ("  [{0,-50}]" -f $Name) -NoNewline
    try {
        $result = & $Body
        if ($result -is [string] -and $result -eq 'SKIP') {
            $script:TestStats.Skip++
            Write-Host " SKIP" -ForegroundColor Yellow
        }
        elseif ($result -eq $false) {
            $script:TestStats.Fail++
            $script:TestFailures += $Name
            Write-Host " FAIL" -ForegroundColor Red
        }
        else {
            $script:TestStats.Pass++
            Write-Host " OK"   -ForegroundColor Green
        }
    }
    catch {
        $script:TestStats.Fail++
        $script:TestFailures += "$Name -> $($_.Exception.Message)"
        Write-Host " FAIL" -ForegroundColor Red
        Write-Host "    $($_.Exception.Message)" -ForegroundColor DarkRed
    }
}

function Test-Rejects {
    <#
        True when the call throws FOR A BUSINESS REASON. A plain try/catch is not
        enough: a missing command throws too, which would turn a test written
        before the function green - without proving anything.
    #>
    param([Parameter(Mandatory)][scriptblock]$Body)

    try {
        & $Body | Out-Null
        return $false
    }
    catch {
        return -not ($_.Exception -is [System.Management.Automation.CommandNotFoundException])
    }
}

#endregion


#region Setup
################################################################################

$repoRoot = Split-Path -Parent $PSScriptRoot
$modulesPath = $repoRoot
$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) "PS7-Core-Tests-$([guid]::NewGuid().ToString('N').Substring(0,8))"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

Write-Host ""
Write-Host "PS7-Core Test Suite" -ForegroundColor Magenta
Write-Host "  PowerShell : $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"
Write-Host "  Modules    : $modulesPath"
Write-Host "  Temp dir   : $tempDir"

if ($env:PSModulePath -notlike "*$modulesPath*") {
    $env:PSModulePath += ";$modulesPath"
}

try {
    Import-Module PS7-Core -Force -ErrorAction Stop
}
catch {
    Write-Host "FATAL: cannot load PS7-Core modules: $_" -ForegroundColor Red
    exit 2
}

#endregion


#region PS7-Core.Runtime tests
################################################################################

if (-not $OnlyUI) {
    Write-TestHeader "PS7-Core.Runtime — Assert-PowerShell7"

    Test-Case "no-op when current PS >= minimum" {
        try {
            Assert-PowerShell7 -MinimumVersion '5.0'
            return $true
        }
        catch { return $false }
    }

    Test-Case "no-op with default minimum (7.0) under current session" {
        try {
            Assert-PowerShell7
            return ($PSVersionTable.PSVersion.Major -ge 7)
        }
        catch { return $false }
    }

    Test-Case "throws when current PS < minimum" {
        try {
            Assert-PowerShell7 -MinimumVersion '99.0'
            return $false
        }
        catch {
            return ($_.Exception.Message -match '99\.0')
        }
    }
}

#endregion


#region PS7-Core.Runtime logging tests
################################################################################

if (-not $OnlyUI) {
    Write-TestHeader "PS7-Core.Runtime — Logging"

    Test-Case "no log file before Initialize-Logging" {
        $p = Join-Path $tempDir 'never-created.log'
        Write-Log -Message 'ignored'
        return (-not (Test-Path $p)) -and ((Get-LogContext).Enabled -eq $false)
    }

    Test-Case "Initialize-Logging creates the file and Write-Log appends a line" {
        $p = Join-Path $tempDir 'basic.log'
        Initialize-Logging -Path $p
        Write-Log -Message 'hello world'
        if (-not (Test-Path $p)) { return $false }
        $line = @(Get-Content -Path $p | Where-Object { $_ -ne '' })[-1]
        return ($line -match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3} \[INFO   \] hello world$')
    }

    Test-Case "Get-LogContext reports the active path and level" {
        $p = Join-Path $tempDir 'context.log'
        Initialize-Logging -Path $p -MinimumLevel Debug
        $ctx = Get-LogContext
        return ($ctx.Enabled -eq $true) -and ($ctx.MinimumLevel -eq 'Debug') -and ($ctx.Path -eq $p)
    }

    Test-Case "MinimumLevel filters out lower levels" {
        $p = Join-Path $tempDir 'filter.log'
        Initialize-Logging -Path $p -MinimumLevel Warning
        Write-Log -Message 'dropped' -Level Info
        Write-Log -Message 'kept' -Level Error
        $content = Get-Content -Path $p -Raw
        return ($content -notmatch 'dropped') -and ($content -match 'kept')
    }

    Test-Case "a write failure disables logging instead of throwing" {
        $sub = Join-Path $tempDir 'doomed'
        $p = Join-Path $sub 'ok-then-broken.log'
        Initialize-Logging -Path $p
        Write-Log -Message 'first'
        # The parent directory disappears: the next write cannot succeed.
        Remove-Item -Path $sub -Recurse -Force
        try {
            Write-Log -Message 'boom' -WarningAction SilentlyContinue
        }
        catch { return $false }
        return ((Get-LogContext).Enabled -eq $false)
    }

    Test-Case "Initialize-Logging throws on an unusable path" {
        try {
            Initialize-Logging -Path 'Z:\no-such-volume\deep\x.log'
            return $false
        }
        catch { return $true }
    }

    Test-Case "PROBE: .UI can resolve Write-Log across the nested boundary" {
        $ui = (Get-Module PS7-Core).NestedModules | Where-Object Name -eq 'PS7-Core.UI'
        if (-not $ui) { return $false }
        $resolved = & $ui { Get-Command Write-Log -ErrorAction SilentlyContinue }
        return ($null -ne $resolved)
    }

    Test-Case "Write-StatusMessage feeds the log with its Type as level" {
        $p = Join-Path $tempDir 'tee.log'
        Initialize-Logging -Path $p
        Write-StatusMessage 'teed message' -Type Warning 6>$null
        $content = Get-Content -Path $p -Raw
        return ($content -match '\[WARNING\] teed message')
    }

    Test-Case "Write-Header feeds the log at Info level" {
        $p = Join-Path $tempDir 'tee-header.log'
        Initialize-Logging -Path $p
        Write-Header 'Section title' 6>$null
        $content = Get-Content -Path $p -Raw
        return ($content -match '\[INFO   \] Section title')
    }

    Test-Case "Write-ProgressBar does NOT feed the log" {
        $p = Join-Path $tempDir 'tee-progress.log'
        Initialize-Logging -Path $p
        Write-ProgressBar -Activity 'Work' -Current 1 -Total 2 6>$null
        Write-ProgressBar -Activity 'Work' -Current 2 -Total 2 -Completed 6>$null
        $content = Get-Content -Path $p -Raw
        return ($content -notmatch 'Work')
    }

    Test-Case "the tee stays silent once logging has disabled itself" {
        $sub = Join-Path $tempDir 'tee-doomed'
        $p = Join-Path $sub 'off.log'
        Initialize-Logging -Path $p
        Remove-Item -Path $sub -Recurse -Force
        try {
            Write-StatusMessage 'no crash' -Type Info -WarningAction SilentlyContinue 6>$null
            return ((Get-LogContext).Enabled -eq $false)
        }
        catch { return $false }
    }
}

#endregion


#region PS7-Core.UI tests
################################################################################

if (-not $OnlyRuntime) {
    Write-TestHeader "PS7-Core.UI — Spectre.Console provider and rendering"

    if ($AutoInstallSpectre -and -not (Get-Module -ListAvailable -Name PwshSpectreConsole)) {
        Write-Host "  Installing PwshSpectreConsole (CurrentUser)..." -ForegroundColor Yellow
        try {
            Install-Module -Name PwshSpectreConsole -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop -WarningAction SilentlyContinue
        }
        catch {
            Write-Host "  Install failed: $_" -ForegroundColor Yellow
        }
    }

    $spectreAvailable = [bool](Get-Module -ListAvailable -Name PwshSpectreConsole)

    # Backend actually tested in this run.
    $script:TargetBackend = switch ($Backend) {
        'Native' { 'Native' }
        'Spectre' { 'Spectre' }
        default { if ($spectreAvailable) { 'Spectre' } else { 'Native' } }
    }
    $script:IsSpectreRun = ($script:TargetBackend -eq 'Spectre')

    Write-Host "  Backend under test: $($script:TargetBackend)" -ForegroundColor DarkGray

    if ($script:IsSpectreRun -and -not $spectreAvailable) {
        Write-Host "  PwshSpectreConsole not installed — UI tests skipped. Run with -AutoInstallSpectre, or -Backend Native." -ForegroundColor Yellow
    }
    else {
        Test-Case "Initialize-EnhancedUI returns initialized context" {
            $ctx = Initialize-EnhancedUI -Backend $script:TargetBackend
            return ($ctx -and $ctx.Initialized -eq $true -and $ctx.Backend -eq $script:TargetBackend)
        }

        Test-Case "Initialize-EnhancedUI -Backend Spectre throws when Spectre is missing" {
            if ($spectreAvailable) { return 'SKIP' }
            try {
                Initialize-EnhancedUI -Backend Spectre | Out-Null
                return "no error thrown"
            }
            catch { return $true }
        }

        Test-Case "the native backend stays selectable even with Spectre installed" {
            $ctx = Initialize-EnhancedUI -Backend Native
            $ok = ($ctx.Backend -eq 'Native') -and ($ctx.UseSpectreConsole -eq $false)
            $null = Initialize-EnhancedUI -Backend $script:TargetBackend
            return $ok
        }

        # For color tests we shadow Write-SpectreHost with a capturing stub so we
        # can assert on exactly what the module passed to the renderer.
        $script:UICapture = [System.Collections.Generic.List[string]]::new()

        function global:Write-SpectreHost { param([string]$s) $script:UICapture.Add($s) }

        Test-Case "Write-StatusMessage Success uses color markup" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            $script:UICapture.Clear()
            Write-StatusMessage 'integration-success' -Type Success
            $line = $script:UICapture -join "`n"
            return ($line -match '(?i)\[green\]') -and ($line -match 'integration-success')
        }

        Test-Case "Write-StatusMessage Error uses color markup" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            $script:UICapture.Clear()
            Write-StatusMessage 'integration-error' -Type Error
            $line = $script:UICapture -join "`n"
            return ($line -match '(?i)\[red\]') -and ($line -match 'integration-error')
        }

        Test-Case "Write-StatusMessage escapes brackets in user content" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            $script:UICapture.Clear()
            Write-StatusMessage 'value=[42]' -Type Info
            $line = $script:UICapture -join "`n"
            # Spectre markup escape: '[' -> '[[', ']' -> ']]'
            return ($line -match '\[\[42\]\]')
        }

        Test-Case "Write-Header does not throw" {
            try { Write-Header 'Test Header'; return $true }
            catch { return $false }
        }

        Test-Case "Write-ProgressBar (intermediate) does not throw" {
            try {
                Write-ProgressBar -Activity 'unit' -Current 1 -Total 10 -Status 'tick'
                Write-ProgressBar -Activity 'unit' -Completed
                return $true
            }
            catch { return $false }
        }

        Test-Case "Write-ProgressBar routes to Spectre inside Start-ProgressScope" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            # $script:ProgressTasks / $script:CurrentProgressContext live in the
            # PS7-Core.UI module's own scope, not this script's — a scriptblock
            # literal here has its own $script: scope. Reach into the module's
            # scope explicitly via the invoke-in-module operator (`& $module {}`).
            $uiModule = (Get-Module PS7-Core).NestedModules | Where-Object Name -eq "PS7-Core.UI"
            $script:sawSpectreTask = $false
            Start-ProgressScope -ScriptBlock {
                Write-ProgressBar -Activity 'scope-unit' -Current 1 -Total 4 -Status 'tick'
                $script:sawSpectreTask = & $uiModule { $script:ProgressTasks.ContainsKey('scope-unit') }
                Write-ProgressBar -Activity 'scope-unit' -Completed
            } | Out-Null
            $tasksEmpty = & $uiModule { $script:ProgressTasks.Count -eq 0 }
            $contextNull = & $uiModule { $null -eq $script:CurrentProgressContext }
            return ($script:sawSpectreTask -and $tasksEmpty -and $contextNull)
        }

        Test-Case "Write-ProgressBar stores a markup-safe task description" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            # Spectre reads a task label as markup: unescaped, a "[1/3]" there
            # names a style that does not exist, and raising the exception STOPS
            # the process. Rendering cannot be triggered here (redirected output,
            # Spectre paints nothing), so the invariant is checked upstream: what
            # is STORED in Description must pass the markup parser.
            $uiModule = (Get-Module PS7-Core).NestedModules | Where-Object Name -eq "PS7-Core.UI"
            $raw = '[1/3] step'
            $script:storedDescription = $null
            $script:sawRawKey = $false
            Start-ProgressScope -ScriptBlock {
                Write-ProgressBar -Activity $raw -Current 1 -Total 3 -Status '[a] project'
                # The dictionary key must stay the RAW Activity: only what goes to
                # Spectre is escaped.
                # Inline literal: $using: is not valid with `& $module {}`.
                $script:sawRawKey = & $uiModule { $script:ProgressTasks.ContainsKey('[1/3] step') }
                $script:storedDescription = & $uiModule { $script:ProgressTasks['[1/3] step'].Description }
                Write-ProgressBar -Activity $raw -Completed
            } | Out-Null

            if (-not $script:sawRawKey) { return $false }
            if ([string]::IsNullOrEmpty($script:storedDescription)) { return $false }

            # Safeguard: the raw label MUST make the parser throw, otherwise this
            # test proves nothing.
            $rawThrows = $false
            try { $null = [Spectre.Console.Markup]::new($raw) }
            catch { $rawThrows = $true }

            $safeParses = $true
            try { $null = [Spectre.Console.Markup]::new($script:storedDescription) }
            catch { $safeParses = $false }

            return ($rawThrows -and $safeParses)
        }

        Test-Case "Start-ProgressScope does not support nesting" {
            try {
                Start-ProgressScope -ScriptBlock {
                    Start-ProgressScope -ScriptBlock { } | Out-Null
                } | Out-Null
                return $false
            }
            catch {
                return ($_.Exception.Message -match 'nesting')
            }
        }

        Test-Case "Write-StatusMessage inside a scope uses AnsiConsole.MarkupLine, not Write-SpectreHost" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            $script:UICapture.Clear()
            Start-ProgressScope -ScriptBlock {
                Write-StatusMessage 'inside-scope' -Type Info
            } | Out-Null
            # If the call had gone through Write-SpectreHost (the outside-scope
            # path), the shadowed stub above would have captured it.
            return ($script:UICapture.Count -eq 0)
        }

        Test-Case "Start-ProgressScope resets module state after the scriptblock throws" {
            $uiModule = (Get-Module PS7-Core).NestedModules | Where-Object Name -eq "PS7-Core.UI"
            try {
                Start-ProgressScope -ScriptBlock {
                    throw 'boom'
                } | Out-Null
            }
            catch { }

            $contextNull = & $uiModule { $null -eq $script:CurrentProgressContext }
            $tasksEmpty = & $uiModule { $script:ProgressTasks.Count -eq 0 }

            # A subsequent normal call must still work — the module isn't left broken.
            $recovered = $false
            try {
                Start-ProgressScope -ScriptBlock {
                    Write-ProgressBar -Activity 'recovery-check' -Current 1 -Total 1
                    Write-ProgressBar -Activity 'recovery-check' -Completed
                } | Out-Null
                $recovered = $true
            }
            catch { $recovered = $false }

            return ($contextNull -and $tasksEmpty -and $recovered)
        }

        Test-Case "Write-StatusMessage still uses Write-SpectreHost outside a scope" {
            if (-not $script:IsSpectreRun) { return 'SKIP' }
            $script:UICapture.Clear()
            Write-StatusMessage 'outside-scope' -Type Info
            $line = $script:UICapture -join "`n"
            return ($line -match 'outside-scope')
        }

        Test-Case "native backend: Write-StatusMessage produces prefixed output" {
            if ($script:IsSpectreRun) { return 'SKIP' }
            $out = (Write-StatusMessage 'native-success' -Type Success 6>&1 | Out-String)
            return ($out -match 'OK:') -and ($out -match 'native-success')
        }

        Test-Case "native backend: every message type is rendered" {
            if ($script:IsSpectreRun) { return 'SKIP' }
            foreach ($t in @('Info', 'Success', 'Warning', 'Error', 'Skipped', 'Debug')) {
                $out = (Write-StatusMessage "type-$t" -Type $t 6>&1 | Out-String)
                if ($out -notmatch "type-$t") { return "type $t without output" }
            }
            return $true
        }

        Test-Case "native backend: Write-Header draws a rule with the title" {
            if ($script:IsSpectreRun) { return 'SKIP' }
            $out = (Write-Header 'Native title' 6>&1 | Out-String)
            # The rule is U+2500 in UTF-8, '-' otherwise: the test follows the same
            # logic as Get-RuleCharNative rather than assuming an encoding.
            $rule = if (-not [Console]::IsOutputRedirected -and [Console]::OutputEncoding.CodePage -eq 65001) { [char]0x2500 } else { '-' }
            return ($out -match 'Native title') -and ($out.Contains([string]$rule))
        }

        Test-Case "native backend: Start-ProgressScope runs the scriptblock" {
            if ($script:IsSpectreRun) { return 'SKIP' }
            $marker = [System.Collections.Generic.List[object]]::new()
            Start-ProgressScope -ScriptBlock {
                Write-ProgressBar -Activity 'native' -Current 1 -Total 2
                $marker.Add('executed')
                Write-ProgressBar -Activity 'native' -Completed
            }
            return ($marker.Count -eq 1 -and $marker[0] -eq 'executed')
        }

        Test-Case "Write-Summary does not throw" {
            try { Write-Summary; return $true }
            catch { return $false }
        }
    }

    Write-TestHeader "PS7-Core.UI — Read-FolderSelection"

    # Scratch tree: root/, root/subA/nested, root/subB, root/excluded-a
    $rfsRoot = Join-Path $tempDir 'rfs-root'
    New-Item -ItemType Directory -Path $rfsRoot -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $rfsRoot 'subA') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $rfsRoot 'subA/nested') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $rfsRoot 'subB') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $rfsRoot 'excluded-a') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $rfsRoot 'excluded-a/child') -Force | Out-Null

    Test-Case "non-interactive returns direct subfolders only" {
        $result = @(Read-FolderSelection -Path $rfsRoot -ExcludeName 'excluded-a', 'excluded-b')
        return (
            $result.Count -eq 2 -and
            -not ($result -contains $rfsRoot) -and
            $result -contains (Join-Path $rfsRoot 'subA') -and
            $result -contains (Join-Path $rfsRoot 'subB')
        )
    }

    Test-Case "nested subfolders are not returned" {
        $result = @(Read-FolderSelection -Path $rfsRoot -ExcludeName 'excluded-a', 'excluded-b')
        return -not ($result -contains (Join-Path $rfsRoot 'subA/nested'))
    }

    Test-Case "excluded subfolder names are left out" {
        $result = @(Read-FolderSelection -Path $rfsRoot -ExcludeName 'excluded-a', 'excluded-b')
        return -not ($result -contains (Join-Path $rfsRoot 'excluded-a'))
    }

    Test-Case "root name does not affect direct-subfolder selection" {
        $excludedRoot = Join-Path $rfsRoot 'excluded-a'
        $result = @(Read-FolderSelection -Path $excludedRoot -ExcludeName 'excluded-a', 'excluded-b')
        return (
            $result.Count -eq 1 -and
            $result -contains (Join-Path $excludedRoot 'child')
        )
    }

    Test-Case "non-existent path throws" {
        try {
            Read-FolderSelection -Path (Join-Path $tempDir 'does-not-exist') | Out-Null
            return $false
        }
        catch { return $true }
    }

    Test-Case "-Interactive with redirected input keeps everything" {
        # [Console]::IsInputRedirected is true in this test host, so Read-Selection's
        # redirected-input guard fires and every candidate is kept unfiltered.
        $result = @(Read-FolderSelection -Path $rfsRoot -ExcludeName 'excluded-a', 'excluded-b' -Interactive)
        return ($result.Count -eq 2)
    }
}

#endregion


#region Read-Confirmation

if (-not $OnlyRuntime) {
    Write-TestHeader "PS7-Core.UI — Read-Confirmation"

    # All these assertions rely on [Console]::IsInputRedirected: in this test host
    # stdin IS redirected, so the non-interactive guard decides and no prompt
    # blocks the run.

    Test-Case "redirected input returns the false default" {
        return ((Read-Confirmation -Message 'Proceed?') -eq $false)
    }

    Test-Case "redirected input returns an explicit -DefaultValue" {
        return ((Read-Confirmation -Message 'Proceed?' -DefaultValue $true) -eq $true)
    }

    Test-Case "returns a real boolean, not a truthy string" {
        return ((Read-Confirmation -Message 'Proceed?' -DefaultValue $true) -is [bool])
    }
}

#endregion


#region Read-TextInput

if (-not $OnlyRuntime) {
    Write-TestHeader "PS7-Core.UI — Read-TextInput"

    Test-Case "redirected input returns -Default" {
        return ((Read-TextInput -Message 'Name?' -Default 'fallback') -eq 'fallback')
    }

    Test-Case "redirected input without -Default throws" {
        return Test-Rejects { Read-TextInput -Message 'Name?' }
    }

    Test-Case "an empty -Default is honoured when -AllowEmpty is set" {
        return ((Read-TextInput -Message 'Name?' -Default '' -AllowEmpty) -eq '')
    }

    Test-Case "an empty -Default without -AllowEmpty throws" {
        return Test-Rejects { Read-TextInput -Message 'Name?' -Default '' }
    }

    Test-Case "a -Default rejected by -Validate throws" {
        return Test-Rejects { Read-TextInput -Message 'Number?' -Default 'abc' -Validate { $_ -match '^\d+$' } }
    }

    Test-Case "a -Default accepted by -Validate is returned" {
        return ((Read-TextInput -Message 'Number?' -Default '42' -Validate { $_ -match '^\d+$' }) -eq '42')
    }
}

#endregion


#region Start-Spinner

if (-not $OnlyRuntime) {
    Write-TestHeader "PS7-Core.UI — Start-Spinner"

    Test-Case "returns the scriptblock's value" {
        return ((Start-Spinner -Message 'Working' -ScriptBlock { 'done' }) -eq 'done')
    }

    Test-Case "nesting is refused" {
        return Test-Rejects {
            Start-Spinner -Message 'outer' -ScriptBlock {
                Start-Spinner -Message 'inner' -ScriptBlock { }
            }
        }
    }

    Test-Case "calling it inside Start-ProgressScope is refused" {
        # Spectre cannot stack a Status in a Progress: the refusal is explicit
        # rather than dependent on the active backend.
        return Test-Rejects {
            Start-ProgressScope -ScriptBlock {
                Start-Spinner -Message 'inner' -ScriptBlock { }
            }
        }
    }

    Test-Case "calling Start-ProgressScope inside it is refused" {
        # The mirror of the previous refusal: Spectre cannot stack a Progress in a
        # Status either, so the ban must apply both ways.
        return Test-Rejects {
            Start-Spinner -Message 'outer' -ScriptBlock {
                Start-ProgressScope -ScriptBlock { }
            }
        }
    }

    Test-Case "an error in the scriptblock propagates" {
        return Test-Rejects { Start-Spinner -Message 'Working' -ScriptBlock { throw 'boom' } }
    }

    Test-Case "state is cleaned up after a failing scriptblock" {
        # Without cleanup in finally, the nesting flag would stay set and this
        # second call would fail with "nesting refused".
        try { Start-Spinner -Message 'Working' -ScriptBlock { throw 'boom' } } catch { }
        return ((Start-Spinner -Message 'Working' -ScriptBlock { 'ok' }) -eq 'ok')
    }
}

#endregion


#region PS7-Core.Crypto tests
################################################################################

if (-not $OnlyRuntime -and -not $OnlyUI) {
    Write-TestHeader "PS7-Core.Crypto - file and string hashing"

    # Public reference vectors: hashing is an exact contract, so compare with known
    # constants rather than with a second run of the same code.
    $abcSha256 = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
    $abcMd5 = '900150983cd24fb0d6963f7d28e17f72'

    $cryptoDir = Join-Path $tempDir 'crypto'
    New-Item -ItemType Directory -Path $cryptoDir -Force | Out-Null

    # -Encoding Byte no longer exists in PS7: write the bytes directly so that
    # Set-Content does not add a line ending to the vector.
    $abcFile = Join-Path $cryptoDir 'abc.txt'
    [System.IO.File]::WriteAllBytes($abcFile, [System.Text.Encoding]::ASCII.GetBytes('abc'))

    # Typical name of a duplicate download, and a wildcard pattern for -Path: this
    # is the case that separates Test-Path -Path from -LiteralPath.
    $bracketFile = Join-Path $cryptoDir 'copy[1].txt'
    [System.IO.File]::WriteAllBytes($bracketFile, [System.Text.Encoding]::ASCII.GetBytes('abc'))

    Test-Case "Get-StringHash SHA256 matches the reference vector" {
        return ((Get-StringHash -String 'abc') -eq $abcSha256)
    }

    Test-Case "Get-StringHash honours -Algorithm and -UpperCase" {
        return (
            (Get-StringHash -String 'abc' -Algorithm MD5) -eq $abcMd5 -and
            (Get-StringHash -String 'abc' -UpperCase) -eq $abcSha256.ToUpper()
        )
    }

    Test-Case "Get-StringHash is encoding-sensitive" {
        # The same text hashes differently in UTF8 and in Unicode: checks that the
        # parameter is really taken into account, not silently ignored.
        return ((Get-StringHash -String 'abc' -Encoding Unicode) -ne $abcSha256)
    }

    Test-Case "Get-FileHashExtended matches the reference vector" {
        return ((Get-FileHashExtended -Path $abcFile) -eq $abcSha256)
    }

    Test-Case "Get-FileHashExtended hashes a name containing brackets" {
        return ((Get-FileHashExtended -Path $bracketFile) -eq $abcSha256)
    }

    Test-Case "Get-FileHashExtended errors on a missing file" {
        $result = Get-FileHashExtended -Path (Join-Path $cryptoDir 'missing.txt') -ErrorAction SilentlyContinue
        return ($null -eq $result)
    }

    Test-Case "Get-FileHashExtended rejects a directory" {
        $result = Get-FileHashExtended -Path $cryptoDir -ErrorAction SilentlyContinue
        return ($null -eq $result)
    }

    Test-Case "Test-FileIntegrity accepts the expected hash, any case" {
        return (
            (Test-FileIntegrity -Path $abcFile -ExpectedHash $abcSha256) -and
            (Test-FileIntegrity -Path $abcFile -ExpectedHash $abcSha256.ToUpper())
        )
    }

    Test-Case "Test-FileIntegrity rejects a mismatched hash" {
        $wrong = '0' * 64
        return (-not (Test-FileIntegrity -Path $abcFile -ExpectedHash $wrong -WarningAction SilentlyContinue))
    }

    Test-Case "Test-FileIntegrity compares with the requested algorithm" {
        return (Test-FileIntegrity -Path $abcFile -ExpectedHash $abcMd5 -Algorithm MD5)
    }

    Test-Case "Test-FileIntegrity returns false on a missing file" {
        $missing = Join-Path $cryptoDir 'missing.txt'
        return (-not (Test-FileIntegrity -Path $missing -ExpectedHash $abcSha256 -ErrorAction SilentlyContinue))
    }
}

#endregion


#region Final report
################################################################################

Write-Host ""
Write-Host ("=" * 72) -ForegroundColor Cyan
Write-Host "  Results" -ForegroundColor Cyan
Write-Host ("=" * 72) -ForegroundColor Cyan
Write-Host ("  PASS : {0}" -f $script:TestStats.Pass) -ForegroundColor Green
Write-Host ("  FAIL : {0}" -f $script:TestStats.Fail) -ForegroundColor Red
Write-Host ("  SKIP : {0}" -f $script:TestStats.Skip) -ForegroundColor Yellow

if ($script:TestFailures.Count -gt 0) {
    Write-Host ""
    Write-Host "  Failures:" -ForegroundColor Red
    foreach ($f in $script:TestFailures) {
        Write-Host "    - $f" -ForegroundColor Red
    }
}

# Cleanup
try { Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue } catch {}

Write-Host ""
exit ([int]($script:TestStats.Fail -gt 0))

#endregion
