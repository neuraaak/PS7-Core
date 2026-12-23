# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
the project adheres to [Semantic Versioning](https://semver.org/).
Dates of versions earlier than 1.4.0 are reconstructed from the git history (no
tag was created).

## [Unreleased]

## [1.4.2] - 2026-12-23

### Changed

- All the text of the repository is now in English: documentation, comments,
  release notes, script messages and test names. No change in behavior.

## [1.4.1] - 2026-12-23

No code change in the module.

### Added

- Publishing to the PowerShell Gallery (`03-publish`), with the `.nupkg`
  attached to the GitHub release. The package contains the MIT license.
- `scripts/Invoke-Check.ps1`: same checks locally, in CI and before publishing.
  It also checks that `CHANGELOG.md` and `ReleaseNotes` describe the current
  version.
- `scripts/Build-Package.ps1`: builds the package, installs it from a throwaway
  repository and checks its exports. Run on every pull request.
- `CONTRIBUTING.md`, `AGENTS.md`, workflow documentation, pre-commit hooks and
  markdownlint configuration.

### Changed

- README: installation from the PowerShell Gallery, badges aligned with the
  other libraries.

### Fixed

- Root manifest: `ReleaseNotes` stopped at version 1.3.0.
- Tests: the expected version was hardcoded, so any version bump made CI fail.

## [1.4.0] - 2026-12-06

### Added

- `PS7-Core.UI`: `Read-Confirmation`, `Read-TextInput` and `Start-Spinner`.
- Non-interactive Pester 5 suite `tests/PS7-Core.Tests.ps1` (manifests, exports,
  hash vectors, Native backend). Does not require PwshSpectreConsole; the
  existing test scripts are kept.
- GitHub Actions continuous integration (Ubuntu and Windows): BOM check,
  PSScriptAnalyzer (fails on `Error` severity only), Pester.
- Dependabot for GitHub Actions.
- Versioned publishing: the `02-tag-sync` workflow creates the `vX.Y.Z` tag and
  the GitHub release (git-cliff notes) for each new version merged into `main`;
  `scripts/Update-Version.ps1` aligns the four manifests and CI checks that they
  carry the same `ModuleVersion`.
- `.editorconfig`, `CHANGELOG.md`, `SECURITY.md`, README badges.

### Changed

- Manifests: `CompatiblePSEditions = @('Core')`, `LicenseUri` and `ProjectUri`
  filled in.
- Encoding: UTF-8 **with BOM** for all PowerShell files, for consistency with
  PS5-Core; the `PSUseBOMForUnicodeEncodedFile` rule is enabled again.

### Fixed

- `PS7-Core.UI`: Spectre markup is escaped in the progress bar.
- `PS7-Core.Runtime`: logging no longer inherits a `-WhatIf` from the caller.
- `PS7-Core.Crypto` declared `PowerShellVersion = '5.1'` instead of `7.0`.

## [1.3.0] - 2026-09-09

### Added

- `PS7-Core.Runtime`: opt-in file logging (`Initialize-Logging`, `Write-Log`,
  `Get-LogContext`).
- `PS7-Core.UI`: `Write-StatusMessage` and `Write-Header` feed the log when it is
  active.

## [1.2.1] - 2026-09-09

### Fixed

- `PS7-Core.Crypto`: `Get-FileHashExtended` resolves paths literally (names
  containing brackets).
- `PS7-Core.UI`: `$UIContext` is no longer declared as an exported variable; use
  `Get-UIContext`.

### Changed

- Single version for the four manifests.

## [1.2.0] - 2026-09-05

### Added

- `PS7-Core.UI`: interchangeable Spectre / Native backends; PwshSpectreConsole
  becomes optional.

## [1.1.0] - 2026-09-04

### Added

- First standalone version, PowerShell 7 only: `Assert-PowerShell7` guard,
  Spectre.Console console UI, file and string hashing.

[Unreleased]: https://github.com/neuraaak/PS7-Core/compare/v1.4.2...HEAD
[1.4.2]: https://github.com/neuraaak/PS7-Core/compare/v1.4.1...v1.4.2
[1.4.1]: https://github.com/neuraaak/PS7-Core/compare/v1.4.0...v1.4.1
[1.4.0]: https://github.com/neuraaak/PS7-Core/releases/tag/v1.4.0
