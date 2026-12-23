<#
    Native backend of PS7-Core.UI - pure PowerShell 7, no external dependency.

    Used when PwshSpectreConsole is missing (a machine where Spectre is
    blocked), or when Initialize-EnhancedUI -Backend Native forces it.

    This file is dot-sourced by PS7-Core.UI.psm1 when the module loads, so its
    functions live in the module scope and see the $script:* variables. They are
    internal: only the public functions of the .psm1 are exported.

    Goal: an ACCEPTABLE rendering, not one identical to Spectre. Aiming for
    visual equivalence would lead back to dead ends already met (a homemade
    inline bar whose status lines stuck to the progress output).
#>

# Usable console width, with a fallback when there is no real host (redirected
# output, scheduled task): RawUI.WindowSize throws or returns 0 there.
function Get-ConsoleWidthNative {
    try {
        $width = $Host.UI.RawUI.WindowSize.Width
        if ($width -gt 20) { return [Math]::Min($width - 1, 120) }
    }
    catch {
        Write-Verbose "Console width unavailable, using default: $_"
    }
    return 78
}

function Write-StatusMessageNative {
    param(
        [string]$Message,
        [string]$Type
    )

    # Same prefixes and same colors as the Spectre backend, so that a script
    # produces recognizable output whichever backend is active.
    switch ($Type) {
        'Info' { Write-Host $Message -ForegroundColor Cyan }
        'Success' { Write-Host "OK: " -ForegroundColor Green -NoNewline; Write-Host $Message }
        'Warning' { Write-Host "WARN: " -ForegroundColor Yellow -NoNewline; Write-Host $Message }
        'Error' { Write-Host "ERROR: " -ForegroundColor Red -NoNewline; Write-Host $Message }
        'Skipped' { Write-Host "SKIP: " -ForegroundColor DarkGray -NoNewline; Write-Host $Message }
        'Debug' { Write-Host "DEBUG: " -ForegroundColor DarkGray -NoNewline; Write-Host $Message }
        default { Write-Host $Message }
    }
}

# Rule character. U+2500 is only readable if the output really is UTF-8: on a
# host with a legacy encoding (unzipped PS7, legacy console, redirected output)
# it comes out as mojibake. The native backend targets precisely those hosts, and
# the risk is asymmetric - ASCII always works - so the thin line is used only
# when there is proof that the encoding supports it.
function Get-RuleCharNative {
    try {
        # Redirected output: [Console]::OutputEncoding says nothing about the
        # decoder downstream (file, pipe, CI capture), where the thin line comes
        # out as mojibake. ASCII keeps the logs readable.
        if ([Console]::IsOutputRedirected) { return '-' }

        if ([Console]::OutputEncoding.CodePage -eq 65001) { return [string][char]0x2500 }
    }
    catch {
        Write-Verbose "Output encoding unavailable: $_"
    }
    return '-'
}

function Write-HeaderNative {
    param(
        [string]$Title,
        [string]$Color = 'Cyan'
    )

    # Equivalent of a Spectre Rule: a title framed by horizontal lines.
    # Deliberately poorer - the accepted price of the degraded mode.
    $consoleColor = try { [System.ConsoleColor]$Color } catch { [System.ConsoleColor]::Cyan }

    $width = Get-ConsoleWidthNative
    $label = " $Title "
    $lead = 2
    $trail = [Math]::Max(0, $width - $lead - $label.Length)
    $rule = Get-RuleCharNative

    Write-Host ($rule * $lead) -ForegroundColor DarkGray -NoNewline
    Write-Host $label -ForegroundColor $consoleColor -NoNewline
    Write-Host ($rule * $trail) -ForegroundColor DarkGray
}

function Write-ProgressBarNative {
    param(
        [string]$Activity,
        [int]$Current,
        [int]$Total,
        [string]$Status,
        [int]$Id,
        [int]$ParentId,
        [switch]$Completed
    )

    # Native Write-Progress, Minimal view: validated under heavy print load
    # (manual repro of 2026-09-04, -PrintEvery 1 over 5000 items). It occupies a
    # dedicated terminal region and so never pollutes the text stream.
    if ($Completed) {
        Write-Progress -Activity $Activity -Id $Id -Completed
        return
    }

    $percentComplete = if ($Total -gt 0) { ($Current / $Total) * 100 } else { 0 }
    $percentComplete = [Math]::Min(100, [Math]::Max(0, $percentComplete))

    $progressParams = @{
        Activity        = $Activity
        Status          = if ($Status) { $Status } else { "$Current of $Total" }
        PercentComplete = $percentComplete
        Id              = $Id
    }

    if ($ParentId -ge 0) {
        $progressParams['ParentId'] = $ParentId
    }

    Write-Progress @progressParams
}

function Start-ProgressScopeNative {
    param(
        [scriptblock]$ScriptBlock
    )

    # Pass-through: there is no live region to open in native mode,
    # Write-ProgressBar uses Write-Progress directly. The scope is still a REAL
    # scope - invoked through '&' exactly like the Spectre backend - so that the
    # child-scope pitfall (a variable reassigned inside is lost on exit; use
    # List[object] + .Add()) behaves identically in both backends. A script
    # validated on one backend therefore behaves the same on the other.
    try {
        & $ScriptBlock $null
    }
    finally {
        # Nothing to tear down on the display side, but cleanup matches Spectre.
        $script:ProgressTasks = @{}
    }
}

function Read-SelectionNative {
    param(
        [object[]]$Items,
        [PSCustomObject[]]$Choices,
        [string]$Message
    )

    # Numbered text prompt. Serves both as the native backend and as the fallback
    # of the Spectre backend when its prompt crashes at runtime.
    Write-Host ""
    Write-StatusMessage $Message -Type Info

    for ($i = 0; $i -lt $Choices.Count; $i++) {
        Write-Host ("  [{0}] {1}" -f ($i + 1), $Choices[$i].Label)
    }

    Write-Host ""
    $answer = Read-Host "Entries to keep (e.g. 1,3,5 - '*' for all - empty for none)"
    $answer = $answer.Trim()

    if ([string]::IsNullOrEmpty($answer)) {
        return @()
    }

    if ($answer -eq '*') {
        return $Items
    }

    $picked = @()

    foreach ($token in $answer.Split(',')) {
        $token = $token.Trim()
        $index = 0

        if ([int]::TryParse($token, [ref]$index) -and $index -ge 1 -and $index -le $Choices.Count) {
            $picked += $Choices[$index - 1].Value
        }
        else {
            Write-StatusMessage "Ignored invalid entry: $token" -Type Warning
        }
    }

    return $picked
}

function Initialize-ConsoleHostNative {
    # The legacy conhost (a .cmd double-clicked from Explorer) does not enable
    # VT100/ANSI processing by default, which makes Spectre's interactive prompts
    # fail. No dependency involved: this is Win32 P/Invoke, so the setup belongs
    # to the native backend and serves both.
    if ($env:OS -eq 'Windows_NT') {
        try {
            $signature = @(
                '[DllImport("kernel32.dll")] public static extern bool GetStdHandle(int handle, out System.IntPtr result);'
                '[DllImport("kernel32.dll")] public static extern bool GetConsoleMode(System.IntPtr handle, out int mode);'
                '[DllImport("kernel32.dll")] public static extern bool SetConsoleMode(System.IntPtr handle, int mode);'
            ) -join [Environment]::NewLine

            $type = Add-Type -MemberDefinition $signature -Name 'ConsoleVT' -Namespace 'PS7CoreUI' -PassThru -ErrorAction Stop

            $STD_OUTPUT_HANDLE = -11
            $ENABLE_VIRTUAL_TERMINAL_PROCESSING = 0x4

            $handle = [System.IntPtr]::Zero
            if ($type::GetStdHandle($STD_OUTPUT_HANDLE, [ref]$handle)) {
                $mode = 0
                if ($type::GetConsoleMode($handle, [ref]$mode)) {
                    $null = $type::SetConsoleMode($handle, $mode -bor $ENABLE_VIRTUAL_TERMINAL_PROCESSING)
                }
            }
        }
        catch {
            Write-Verbose "Failed to enable VT100 processing on the console: $_"
        }
    }

    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
        $OutputEncoding = [System.Text.Encoding]::UTF8
    }
    catch {
        Write-Verbose "Failed to set UTF-8 encoding: $_"
    }
}

function Read-ConfirmationNative {
    param(
        [string]$Message,
        [bool]$DefaultValue
    )

    # Also the fallback of the Spectre backend when its prompt crashes.
    $hint = if ($DefaultValue) { '[Y/n]' } else { '[y/N]' }

    while ($true) {
        Write-Host ""
        $answer = (Read-Host "$Message $hint").Trim()

        # Empty input = accept the default offered by the label.
        if ([string]::IsNullOrEmpty($answer)) {
            return $DefaultValue
        }

        switch -Regex ($answer) {
            '^(y|yes|o|oui)$' { return $true }
            '^(n|no|non)$' { return $false }
            default {
                Write-StatusMessage "Answer 'y' or 'n'." -Type Warning
            }
        }
    }
}

function Read-TextInputNative {
    param(
        [string]$Message,
        [string]$Default,
        [bool]$HasDefault,
        [bool]$AllowEmpty,
        [scriptblock]$Validate
    )

    $hint = if ($HasDefault -and -not [string]::IsNullOrEmpty($Default)) { " [$Default]" } else { '' }

    while ($true) {
        Write-Host ""
        $answer = (Read-Host "$Message$hint").Trim()

        if ([string]::IsNullOrEmpty($answer) -and $HasDefault) {
            $answer = $Default
        }

        $rejection = Get-TextInputRejectionNative -Value $answer -AllowEmpty $AllowEmpty -Validate $Validate

        if ($null -eq $rejection) {
            return $answer
        }

        Write-StatusMessage $rejection -Type Warning
    }
}

function Get-TextInputRejectionNative {
    <#
        Returns $null when the value is acceptable, otherwise the reason for the
        rejection. Shared by both backends AND by the non-interactive guard: this
        is the only place that decides what valid input is, so that a value
        rejected at the prompt cannot be accepted as a default.
    #>
    param(
        [string]$Value,
        [bool]$AllowEmpty,
        [scriptblock]$Validate
    )

    if ([string]::IsNullOrEmpty($Value) -and -not $AllowEmpty) {
        return 'A value is required.'
    }

    if ($null -eq $Validate) {
        return $null
    }

    # $_ in the validation scriptblock: this is the PowerShell convention
    # (ValidateScript), and callers expect it rather than a named parameter.
    $accepted = ForEach-Object -InputObject $Value -Process $Validate

    if ($accepted) {
        return $null
    }

    return "Value '$Value' is not valid."
}

function Start-SpinnerNative {
    param(
        [string]$Message,
        [scriptblock]$ScriptBlock
    )

    # No animation here: running one would need a concurrent runspace for a purely
    # cosmetic gain. The native backend announces, then runs, as it already does
    # for the progress bar.
    Write-StatusMessage "$Message..." -Type Info
    return & $ScriptBlock
}
