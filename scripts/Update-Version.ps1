<#
.SYNOPSIS
    Fixe la version de PS7-Core dans les quatre manifestes.

.DESCRIPTION
    `ModuleVersion` du manifeste racine fait foi pour toute la bibliothèque, et
    les quatre manifestes portent le même numéro (vérifié par la CI). Ce script
    réécrit la ligne `ModuleVersion` de chacun, en conservant l'encodage (UTF-8
    avec BOM) et les fins de ligne du fichier.

    Une fois la modification fusionnée sur main, le workflow 02-tag-sync crée le
    tag vX.Y.Z et la release GitHub correspondante.

.PARAMETER Version
    Nouvelle version au format X.Y.Z (versionnage sémantique, sans suffixe :
    `ModuleVersion` est un System.Version).

.EXAMPLE
    ./scripts/Update-Version.ps1 -Version 1.5.0

.EXAMPLE
    ./scripts/Update-Version.ps1 -Version 1.5.0 -WhatIf
    Affiche les fichiers qui seraient modifiés, sans rien écrire.
#>

#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess)]
param (
    [Parameter(Mandatory)]
    [ValidatePattern('^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$', ErrorMessage = "'{0}' n'est pas une version X.Y.Z valide.")]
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
        throw "$path : $($found.Count) ligne(s) ModuleVersion trouvée(s), 1 attendue."
    }

    $current = [regex]::Match($content, "(?m)^\s*ModuleVersion\s*=\s*'([^']*)'").Groups[1].Value
    if ($current -eq $Version) {
        Write-Verbose "$path : déjà en $Version."
        continue
    }

    $updated = [regex]::Replace($content, $pattern, "`${1}$Version`${2}")
    if ($PSCmdlet.ShouldProcess($path, "ModuleVersion $current -> $Version")) {
        [System.IO.File]::WriteAllText($path, $updated, $utf8Bom)
        Write-Output "$current -> $Version  $path"
    }
}
