<#
.SYNOPSIS
    Check of the Spectre UI backend: robustness + visual rendering.

.DESCRIPTION
    Two parts, defined in UiBackendChecks.ps1 (shared with the other launcher, so
    that both backends are measured in exactly the same way):

      - Robustness: automatic assertions on invalid arguments, boundary values,
        wrong types, markup injection and behavior parity between backends. Exit
        code 1 if a case fails.
      - Rendering: output to inspect by eye. A redirected shell renders neither
        Write-Progress nor Spectre, so this part only makes sense in a REAL
        terminal.

    Requires PwshSpectreConsole. If the module is missing, the script says so and
    exits with 0: that is a host without Spectre, not a failure.

.PARAMETER SkipVisual
    Runs only the assertions. Usable from a redirected shell or in CI.

.PARAMETER OnlyVisual
    Runs only the visual demonstration.

.EXAMPLE
    .\Show-UiBackend.Spectre.ps1
    Assertions, then rendering.

.EXAMPLE
    .\Show-UiBackend.Spectre.ps1 -SkipVisual
    Assertions only, usable without a terminal.
#>

#Requires -Version 7.0

[CmdletBinding()]
param (
    [switch]$SkipVisual,
    [switch]$OnlyVisual,

    # Extreme values (4000-character message, 400-character title): thorough but
    # noisy, since the Spectre backend cannot be silenced.
    [switch]$Thorough
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'UiBackendChecks.ps1')

exit (Invoke-UiBackendCheck -Backend Spectre -SkipVisual:$SkipVisual -OnlyVisual:$OnlyVisual -Thorough:$Thorough)
