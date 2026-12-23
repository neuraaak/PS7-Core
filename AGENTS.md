# AGENTS.md — PS7-Core

Reference file for AI agents working on this repository.
Read it in full before making any change.

## Project identity

| Field          | Value                                                     |
| -------------- | --------------------------------------------------------- |
| **Name**       | PS7-Core                                                  |
| **Version**    | `ModuleVersion` in `PS7-Core/PS7-Core.psd1`               |
| **PowerShell** | 7.0+ only (Core edition)                                  |
| **License**    | MIT                                                       |
| **PSGallery**  | <https://www.powershellgallery.com/packages/PS7-Core>     |
| **Twin**       | <https://github.com/neuraaak/PS5-Core>                    |

## Architecture

```text
PS7-Core/                  published meta-module, loads the three submodules
├── PS7-Core.Runtime/      version guard, file logging
├── PS7-Core.UI/           console: `Spectre` and `Native` backends
└── PS7-Core.Crypto/       file and string hashing
scripts/                   checks, package build, version
tests/                     Pester (*.Tests.ps1) and manual scripts
```

The README explains the design choices. Read it before questioning them: several
obvious "simplifications" are ruled out there, with the reason.

## Commands

```powershell
pwsh -NoProfile -File scripts/Invoke-Check.ps1      # all the CI checks
pwsh -NoProfile -File scripts/Build-Package.ps1     # builds and verifies the package
```

## Conventions

- PowerShell sources in UTF-8 **with BOM** and CRLF.
- Stroustrup style, 4 spaces (`PSScriptAnalyzerSettings.psd1`).
- `FunctionsToExport` is updated in the submodule **and** at the root.
- Public surface identical to that of PS5-Core, except for the guard's name.
- No mandatory dependency.
- Commits: [Conventional Commits](https://www.conventionalcommits.org/en/), in
  lowercase, `type(scope): message`.

## Not without explicit approval

- Bumping `ModuleVersion`: once merged into `main`, a new version is published to
  the PowerShell Gallery, where it can no longer be replaced.
- Changing the workflows, moving a tag or force-pushing.
- Adding a dependency or removing an exported function.
