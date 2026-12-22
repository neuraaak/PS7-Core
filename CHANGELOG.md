# Journal des modifications

Toutes les modifications notables de ce projet sont consignées ici.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le
projet adhère au [versionnage sémantique](https://semver.org/lang/fr/).
Les dates des versions antérieures à 1.4.0 sont reconstituées depuis
l'historique git (aucun tag n'a été posé).

## [Non publié]

## [1.4.1] - 2026-12-23

Aucun changement de code dans le module.

### Ajouté

- Publication sur la PowerShell Gallery (`03-publish`), avec le `.nupkg` joint
  à la release GitHub. Le package contient la licence MIT.
- `scripts/Invoke-Check.ps1` : mêmes contrôles en local, en CI et avant
  publication. Il vérifie aussi que `CHANGELOG.md` et `ReleaseNotes` décrivent
  la version courante.
- `scripts/Build-Package.ps1` : construit le package, l'installe depuis un dépôt
  jetable et contrôle ses exports. Lancé sur chaque pull request.
- `CONTRIBUTING.md`, `AGENTS.md`, documentation des workflows, hooks pre-commit
  et configuration markdownlint.

### Modifié

- README : installation depuis la PowerShell Gallery, badges alignés sur les
  autres bibliothèques.

### Corrigé

- Manifeste racine : `ReleaseNotes` s'arrêtait à la version 1.3.0.
- Tests : la version attendue était codée en dur, donc toute montée de version
  faisait échouer la CI.

## [1.4.0] - 2026-12-06

### Ajouté

- `PS7-Core.UI` : `Read-Confirmation`, `Read-TextInput` et `Start-Spinner`.
- Suite Pester 5 non interactive `tests/PS7-Core.Tests.ps1` (manifestes,
  exports, vecteurs de hachage, backend Native). Ne requiert pas
  PwshSpectreConsole ; les scripts de test existants sont conservés.
- Intégration continue GitHub Actions (Ubuntu et Windows) : vérification du
  BOM, PSScriptAnalyzer (échec sur la sévérité `Error` uniquement), Pester.
- Dependabot pour les actions GitHub.
- Publication versionnée : le workflow `02-tag-sync` crée le tag `vX.Y.Z` et
  la release GitHub (notes git-cliff) à chaque nouvelle version fusionnée sur
  `main` ; `scripts/Update-Version.ps1` aligne les quatre manifestes et la CI
  vérifie qu'ils portent le même `ModuleVersion`.
- `.editorconfig`, `CHANGELOG.md`, `SECURITY.md`, badges du README.

### Modifié

- Manifestes : `CompatiblePSEditions = @('Core')`, `LicenseUri` et
  `ProjectUri` renseignés.
- Encodage : UTF-8 **avec BOM** pour tous les fichiers PowerShell, par
  cohérence avec PS5-Core ; la règle `PSUseBOMForUnicodeEncodedFile` est
  réactivée.

### Corrigé

- `PS7-Core.UI` : le markup Spectre est échappé dans la barre de progression.
- `PS7-Core.Runtime` : la journalisation n'hérite plus d'un `-WhatIf` de
  l'appelant.
- `PS7-Core.Crypto` déclarait `PowerShellVersion = '5.1'` au lieu de `7.0`.

## [1.3.0] - 2026-09-09

### Ajouté

- `PS7-Core.Runtime` : journalisation fichier opt-in (`Initialize-Logging`,
  `Write-Log`, `Get-LogContext`).
- `PS7-Core.UI` : `Write-StatusMessage` et `Write-Header` alimentent le log
  lorsqu'il est actif.

## [1.2.1] - 2026-09-09

### Corrigé

- `PS7-Core.Crypto` : `Get-FileHashExtended` résout les chemins littéralement
  (noms contenant des crochets).
- `PS7-Core.UI` : `$UIContext` n'est plus déclaré comme variable exportée ;
  utiliser `Get-UIContext`.

### Modifié

- Version unique pour les quatre manifestes.

## [1.2.0] - 2026-09-05

### Ajouté

- `PS7-Core.UI` : backends Spectre / Native interchangeables ;
  PwshSpectreConsole devient optionnel.

## [1.1.0] - 2026-09-04

### Ajouté

- Première version autonome, PowerShell 7 uniquement : garde
  `Assert-PowerShell7`, UI console Spectre.Console, hachage de fichiers et de
  chaînes.

[Non publié]: https://github.com/neuraaak/PS7-Core/compare/v1.4.1...HEAD
[1.4.1]: https://github.com/neuraaak/PS7-Core/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/neuraaak/PS7-Core/releases/tag/v1.4.0
