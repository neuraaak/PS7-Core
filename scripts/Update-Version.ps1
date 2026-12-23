<#
.SYNOPSIS
    Sets the PS7-Core version in the four manifests.

.DESCRIPTION
    `ModuleVersion` of the root manifest is authoritative for the whole library,
    and the four manifests carry the same number (checked by CI). This script
    rewrites the `ModuleVersion` line of each one, preserving the encoding (UTF-8
    with BOM) and the line endings of the file.

    Once the change is merged into main, the 02-tag-sync workflow creates the
    vX.Y.Z tag and the matching GitHub release.

.PARAMETER Version
    New version in X.Y.Z format (semantic versioning, without suffix:
    `ModuleVersion` is a System.Version).

.EXAMPLE
    ./scripts/Update-Version.ps1 -Version 1.5.0

.EXAMPLE
    ./scripts/Update-Version.ps1 -Version 1.5.0 -WhatIf
    Shows the files that would be changed, without writing anything.
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess)]
param (
    [Parameter(Mandatory)]
    [ValidatePattern('^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$', ErrorMessage = "'{0}' is not a valid X.Y.Z version.")]
    [string]$Version
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath 'PS7-Core'
$manifests = @(
    'PS7-Core.psd1'
    'PS7-Core.Runtime/PS7-Core.Runtime.psd1'
    'PS7-Core.UI/PS7-Core.UI.psd1'
    'PS7-Core.Crypto/PS7-Core.Crypto.psd1'
) | ForEach-Object { (Resolve-Path -LiteralPath (Join-Path -Path $root -ChildPath $_)).Path }

$pattern = "(?m)^(\s*ModuleVersion\s*=\s*')[^']*(')"
$utf8Bom = [System.Text.UTF8Encoding]::new($true)

foreach ($path in $manifests) {
    $content = [System.IO.File]::ReadAllText($path)
    $found = [regex]::Matches($content, $pattern)
    if ($found.Count -ne 1) {
        throw "${path}: $($found.Count) ModuleVersion line(s) found, 1 expected."
    }

    $current = [regex]::Match($content, "(?m)^\s*ModuleVersion\s*=\s*'([^']*)'").Groups[1].Value
    if ($current -eq $Version) {
        Write-Verbose "${path}: already at $Version."
        continue
    }

    $updated = [regex]::Replace($content, $pattern, "`${1}$Version`${2}")
    if ($PSCmdlet.ShouldProcess($path, "ModuleVersion $current -> $Version")) {
        [System.IO.File]::WriteAllText($path, $updated, $utf8Bom)
        Write-Output "$current -> $Version  $path"
    }
}
