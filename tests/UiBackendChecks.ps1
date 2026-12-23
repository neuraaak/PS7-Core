<#
    Scenarios shared by Show-UiBackend.Spectre.ps1 and Show-UiBackend.Native.ps1.

    Two parts:
      1. Robustness - automatic assertions: invalid arguments, boundary values,
         wrong types, markup injection, parity between backends.
      2. Rendering - visual output to inspect by eye, the only way to judge the
         display (a redirected shell renders neither Write-Progress nor Spectre).

    This file is dot-sourced, it does not run on its own.
#>

$script:Checks = @{ Pass = 0; Fail = 0; Skip = 0 }
$script:CheckFailures = [System.Collections.Generic.List[string]]::new()

function Assert-Check {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][scriptblock]$Body
    )
    $status = $null
    $color = 'Green'
    try {
        # 6>$null: the functions under test write through Write-Host, whose
        # information stream can be suppressed. Without this, the 4000-character
        # test floods the screen and makes the suite unreadable - yet this is a
        # tool to run after every change. Showing the output is the job of the
        # visual part. (The Spectre backend writes straight to the console and
        # escapes this redirection: a few lines remain, harmless.)
        $result = & $Body 6>$null
        if ($result -eq $true) {
            $script:Checks.Pass++
            $status = 'OK'
        }
        elseif ($result -eq 'SKIP') {
            $script:Checks.Skip++
            $status = 'SKIP'
            $color = 'DarkGray'
        }
        else {
            $script:Checks.Fail++
            $script:CheckFailures.Add("$Name -> $result")
            $status = "FAIL  $result"
            $color = 'Red'
        }
    }
    catch {
        $script:Checks.Fail++
        $script:CheckFailures.Add("$Name -> $($_.Exception.Message)")
        $status = "FAIL  $($_.Exception.Message)"
        $color = 'Red'
    }

    # The label is printed AFTER the run, as one complete line: writing a label
    # with -NoNewline and then letting the function under test (and
    # Write-Progress) write into it corrupts the display in a real terminal.
    Write-Host ("  [{0,-58}] {1}" -f $Name, $status) -ForegroundColor $color
}

# True if the scriptblock throws, false otherwise. For "must refuse" cases.
function Test-Throws {
    param([scriptblock]$Body)
    try { & $Body | Out-Null; return $false } catch { return $true }
}

function Invoke-RobustnessChecks {
    param(
        [string]$Backend,

        # Extreme values. Without -Thorough, long inputs stay readable: the
        # Spectre backend writes straight to the console and escapes any stream
        # redirection, so a 4000-character message floods the screen. The renderer
        # is NOT neutralized to keep things quiet - checking that it withstands a
        # long input is part of the point of the test - the extreme is simply made
        # optional.
        [switch]$Thorough
    )

    $longMessage = if ($Thorough) { 4000 } else { 400 }
    $longTitle = if ($Thorough) { 400 } else { 120 }

    Write-Host ""
    Write-Host "  Robustness - $Backend backend" -ForegroundColor Cyan
    Write-Host ("  " + "-" * 62) -ForegroundColor DarkGray

    # --- Write-StatusMessage: out-of-contract arguments -------------------

    Assert-Check "Write-StatusMessage refuses an unknown -Type" {
        Test-Throws { Write-StatusMessage 'x' -Type 'Chartreuse' }
    }

    # A display function must be total: a script that passes an empty or null
    # variable must not crash because of it.
    Assert-Check "Write-StatusMessage tolerates a null message" {
        Write-StatusMessage $null -Type Info
        return $true
    }

    Assert-Check "Write-StatusMessage accepts an empty string" {
        Write-StatusMessage '' -Type Info
        return $true
    }

    Assert-Check "Write-StatusMessage accepts a multi-line message" {
        Write-StatusMessage ("line1" + [Environment]::NewLine + "line2") -Type Info
        return $true
    }

    Assert-Check "Write-StatusMessage accepts a $longMessage-character message" {
        Write-StatusMessage ('a' * $longMessage) -Type Info
        return $true
    }

    Assert-Check "Write-StatusMessage accepts accents" {
        Write-StatusMessage 'accented text: ok' -Type Success
        return $true
    }

    # Markup supplied by the user must never be interpreted as a rendering tag:
    # that is an injection, not styling.
    Assert-Check "Write-StatusMessage does not interpret user markup" {
        if ((Get-UIContext).Backend -eq 'Spectre') {
            # Write-SpectreHost writes straight to the console, outside the
            # capturable streams: shadow it with a stub to see what it is given.
            $script:MarkupCapture = [System.Collections.Generic.List[string]]::new()
            function global:Write-SpectreHost { param([string]$s) $script:MarkupCapture.Add($s) }
            try {
                Write-StatusMessage '[red]injection[/]' -Type Info
                $line = $script:MarkupCapture -join ' '
                # Expected Spectre escape: '[' -> '[[' and ']' -> ']]'
                return ($line -match '\[\[red\]\]') -and ($line -match 'injection')
            }
            finally {
                Remove-Item function:global:Write-SpectreHost -ErrorAction SilentlyContinue
            }
        }

        $out = (Write-StatusMessage '[red]injection[/]' -Type Info 6>&1 | Out-String)
        return $out -match 'injection'
    }

    Assert-Check "Write-StatusMessage accepts unbalanced brackets" {
        Write-StatusMessage 'value=[42' -Type Info
        Write-StatusMessage 'value=43]' -Type Info
        return $true
    }

    Assert-Check "Write-StatusMessage accepts a coercible non-string" {
        Write-StatusMessage 42 -Type Info
        return $true
    }

    # --- Write-ProgressBar: boundary values -------------------------------

    Assert-Check "Write-ProgressBar tolerates Total = 0 (no division by zero)" {
        Write-ProgressBar -Activity 'boundary' -Current 5 -Total 0
        Write-ProgressBar -Activity 'boundary' -Completed
        return $true
    }

    Assert-Check "Write-ProgressBar clamps Current > Total" {
        Write-ProgressBar -Activity 'boundary' -Current 500 -Total 10
        Write-ProgressBar -Activity 'boundary' -Completed
        return $true
    }

    Assert-Check "Write-ProgressBar clamps a negative Current" {
        Write-ProgressBar -Activity 'boundary' -Current -20 -Total 10
        Write-ProgressBar -Activity 'boundary' -Completed
        return $true
    }

    # The CONTRACT is checked through metadata, without triggering binding:
    # omitting a mandatory parameter opens an interactive prompt in a real
    # terminal (verified), which would hang this suite.
    Assert-Check "Write-ProgressBar declares Activity mandatory" {
        $attr = (Get-Command Write-ProgressBar).Parameters['Activity'].Attributes |
            Where-Object { $_ -is [System.Management.Automation.ParameterAttribute] }
        return [bool]($attr.Mandatory -contains $true)
    }

    Assert-Check "Write-ProgressBar refuses a null Activity" {
        Test-Throws { Write-ProgressBar -Activity $null -Current 1 -Total 2 }
    }

    Assert-Check "Write-ProgressBar -Completed without prior progress" {
        Write-ProgressBar -Activity 'never-started' -Completed
        return $true
    }

    Assert-Check "Write-ProgressBar refuses a non-numeric Total" {
        Test-Throws { Write-ProgressBar -Activity 'x' -Current 1 -Total 'many' }
    }

    # --- Write-Header: rendering limits -----------------------------------

    Assert-Check "Write-Header accepts a title wider than the console" {
        Write-Header ('T' * $longTitle)
        return $true
    }

    Assert-Check "Write-Header tolerates an unknown color" {
        Write-Header 'unknown color' -Color 'Chartreuse'
        return $true
    }

    Assert-Check "Write-Header refuses a null title" {
        Test-Throws { Write-Header $null }
    }

    # --- Read-Selection: degenerate inputs --------------------------------

    Assert-Check "Read-Selection on an empty collection returns nothing" {
        $r = @(Read-Selection -Items @() -Message 'empty')
        return $r.Count -eq 0
    }

    Assert-Check "Read-Selection with redirected input keeps everything" {
        # Only valid when stdin IS redirected: otherwise the function shows a real
        # prompt and waits for the user, which an assertion can neither drive nor
        # interpret (observed in a real terminal).
        if (-not [Console]::IsInputRedirected) { return 'SKIP' }
        $items = @('a', 'b', 'c')
        $r = @(Read-Selection -Items $items -Message 'redirected')
        return $r.Count -eq 3
    }

    Assert-Check "Read-Selection accepts a LabelProperty missing from the objects" {
        if (-not [Console]::IsInputRedirected) { return 'SKIP' }
        $items = @([PSCustomObject]@{ Other = 1 })
        $r = @(Read-Selection -Items $items -LabelProperty 'Nonexistent')
        return $r.Count -eq 1
    }

    # --- Start-ProgressScope: contract and parity -------------------------

    Assert-Check "Start-ProgressScope refuses nesting" {
        Test-Throws { Start-ProgressScope { Start-ProgressScope { } } }
    }

    Assert-Check "Start-ProgressScope resets its state after an exception" {
        try { Start-ProgressScope { throw 'boom' } } catch { }
        # A second opening must succeed: otherwise the sentinel is still set.
        Start-ProgressScope { }
        return $true
    }

    Assert-Check "Start-ProgressScope propagates the scriptblock output" {
        $r = Start-ProgressScope { 'return-value' }
        return ($r -contains 'return-value')
    }

    Assert-Check "Start-ProgressScope refuses a missing scriptblock" {
        Test-Throws { Start-ProgressScope -ScriptBlock $null }
    }

    Assert-Check "the child-scope pitfall behaves the same in both backends" {
        # += on an array is lost (local copy); .Add() on a List survives.
        $lost = @()
        $kept = [System.Collections.Generic.List[object]]::new()
        Start-ProgressScope {
            $lost += 'x'
            $kept.Add('x')
        }
        return ($lost.Count -eq 0) -and ($kept.Count -eq 1)
    }

    # --- Start-Spinner: contract and parity -------------------------------

    Assert-Check "Start-Spinner propagates the scriptblock output" {
        $r = Start-Spinner -Message 'work' -ScriptBlock { 'return-value' }
        return ($r -contains 'return-value')
    }

    Assert-Check "Start-Spinner refuses nesting" {
        Test-Throws { Start-Spinner -Message 'a' -ScriptBlock { Start-Spinner -Message 'b' -ScriptBlock { } } }
    }

    Assert-Check "Start-Spinner and Start-ProgressScope refuse each other" {
        # Spectre can stack neither a Status in a Progress nor the reverse: both
        # directions are refused explicitly, so that the contract does not depend
        # on the active backend.
        $oneWay = Test-Throws { Start-ProgressScope { Start-Spinner -Message 'x' -ScriptBlock { } } }
        $otherWay = Test-Throws { Start-Spinner -Message 'x' -ScriptBlock { Start-ProgressScope { } } }
        return $oneWay -and $otherWay
    }

    Assert-Check "Start-Spinner resets its state after an exception" {
        try { Start-Spinner -Message 'work' -ScriptBlock { throw 'boom' } } catch { }
        # A second call must succeed: otherwise the sentinel is still set.
        Start-Spinner -Message 'work' -ScriptBlock { } | Out-Null
        return $true
    }

    Assert-Check "Start-Spinner refuses a missing scriptblock" {
        Test-Throws { Start-Spinner -Message 'work' -ScriptBlock $null }
    }

    # --- Prompts: non-interactive contract --------------------------------

    Assert-Check "Read-Confirmation with redirected input returns the default" {
        # Only valid when stdin IS redirected: otherwise the function shows a real
        # prompt and waits for the user, which an assertion can neither drive nor
        # interpret.
        if (-not [Console]::IsInputRedirected) { return 'SKIP' }
        return ((Read-Confirmation -Message 'continue?') -eq $false) -and
        ((Read-Confirmation -Message 'continue?' -DefaultValue $true) -eq $true)
    }

    Assert-Check "Read-TextInput with redirected input returns -Default" {
        if (-not [Console]::IsInputRedirected) { return 'SKIP' }
        return (Read-TextInput -Message 'name?' -Default 'fallback') -eq 'fallback'
    }

    Assert-Check "Read-TextInput redirected without -Default throws" {
        if (-not [Console]::IsInputRedirected) { return 'SKIP' }
        return Test-Throws { Read-TextInput -Message 'name?' }
    }

    Assert-Check "Get-UIContext exposes the backend actually active" {
        return (Get-UIContext).Backend -eq $Backend
    }
}

function Invoke-VisualDemo {
    param([string]$Backend)

    Write-Host ""
    Write-Host "  Visual rendering - $Backend backend" -ForegroundColor Cyan
    Write-Host "  (inspect by eye: colors, alignment, artifacts)" -ForegroundColor DarkGray
    Write-Host ""

    Write-Header "$Backend demonstration"

    foreach ($type in @('Info', 'Success', 'Warning', 'Error', 'Skipped', 'Debug')) {
        Write-StatusMessage "message of type $type" -Type $type
    }

    Write-Host ""
    Write-Host "  Progress alone (50 steps):" -ForegroundColor DarkGray
    Start-ProgressScope {
        for ($i = 1; $i -le 50; $i++) {
            Write-ProgressBar -Activity 'Processing' -Current $i -Total 50 -Status "item-$i"
            Start-Sleep -Milliseconds 25
        }
        Write-ProgressBar -Activity 'Processing' -Completed
    }

    Write-Host ""
    Write-Host "  Progress + interleaved messages (the case that used to corrupt the display):" -ForegroundColor DarkGray
    Start-ProgressScope {
        for ($i = 1; $i -le 60; $i++) {
            Write-ProgressBar -Activity 'Analysis' -Current $i -Total 60 -Status "file-$i"
            if ($i % 5 -eq 0) {
                Write-StatusMessage "conflict on file-$i.jpg" -Type Warning
            }
            Start-Sleep -Milliseconds 25
        }
        Write-ProgressBar -Activity 'Analysis' -Completed
    }

    Write-Host ""
    Write-Host "  Two simultaneous bars:" -ForegroundColor DarkGray
    Start-ProgressScope {
        for ($i = 1; $i -le 40; $i++) {
            Write-ProgressBar -Activity 'Scan' -Current $i -Total 40
            Write-ProgressBar -Activity 'Hash' -Current ([Math]::Min($i * 2, 40)) -Total 40 -Id 1
            Start-Sleep -Milliseconds 25
        }
        Write-ProgressBar -Activity 'Scan' -Completed
        Write-ProgressBar -Activity 'Hash' -Completed -Id 1
    }

    Write-Summary "Summary"
    Write-StatusMessage "Processed: 60" -Type Info
    Write-StatusMessage "Succeeded: 58" -Type Success
    Write-StatusMessage "Failed:    2" -Type Error
}

function Invoke-UiBackendCheck {
    param(
        [Parameter(Mandatory)][ValidateSet('Spectre', 'Native')][string]$Backend,
        [switch]$SkipVisual,
        [switch]$OnlyVisual,
        [switch]$Thorough
    )

    $modulesRoot = Split-Path -Parent $PSScriptRoot
    if ($env:PSModulePath -notlike "*$modulesRoot*") {
        $env:PSModulePath = "$modulesRoot;$env:PSModulePath"
    }
    Import-Module PS7-Core -Force -ErrorAction Stop

    Write-Host ""
    Write-Host ("=" * 66) -ForegroundColor Magenta
    Write-Host "  PS7-Core.UI - $Backend backend" -ForegroundColor Magenta
    Write-Host "  PowerShell $($PSVersionTable.PSVersion)   output encoding: $([Console]::OutputEncoding.WebName)"
    Write-Host ("=" * 66) -ForegroundColor Magenta

    try {
        $ctx = Initialize-EnhancedUI -Backend $Backend
    }
    catch {
        Write-Host ""
        Write-Host "  Backend '$Backend' unavailable: $($_.Exception.Message)" -ForegroundColor Yellow
        return 0
    }

    if ($ctx.Backend -ne $Backend) {
        Write-Host "  Unexpected resolved backend: $($ctx.Backend)" -ForegroundColor Red
        return 1
    }

    if (-not $OnlyVisual) { Invoke-RobustnessChecks -Backend $Backend -Thorough:$Thorough }
    if (-not $SkipVisual) { Invoke-VisualDemo -Backend $Backend }

    Write-Host ""
    Write-Host ("=" * 66) -ForegroundColor Magenta
    if ($OnlyVisual) {
        Write-Host "  Rendering finished (no assertion run)." -ForegroundColor Green
        return 0
    }

    $color = if ($script:Checks.Fail) { 'Red' } else { 'Green' }
    Write-Host "  Robustness: PASS $($script:Checks.Pass)  FAIL $($script:Checks.Fail)  SKIP $($script:Checks.Skip)" -ForegroundColor $color
    foreach ($f in $script:CheckFailures) {
        Write-Host "    - $f" -ForegroundColor Red
    }
    Write-Host ""

    return [int]($script:Checks.Fail -gt 0)
}
