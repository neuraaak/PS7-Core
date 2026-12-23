# PS7-Core

[![PSGallery version](https://img.shields.io/powershellgallery/v/PS7-Core?style=flat&label=PSGallery&logo=powershell&logoColor=white&cacheSeconds=900)](https://www.powershellgallery.com/packages/PS7-Core)
[![PowerShell versions](https://img.shields.io/badge/PowerShell-7%2B-5391FE?style=flat&logo=powershell&logoColor=white&cacheSeconds=900)](https://github.com/PowerShell/PowerShell)
[![License](https://img.shields.io/badge/license-MIT-green?style=flat&logo=github&logoColor=white&cacheSeconds=900)](https://github.com/neuraaak/PS7-Core/blob/main/LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/neuraaak/PS7-Core/02-tag-sync.yml?branch=main&style=flat&label=ci&logo=githubactions&logoColor=white&cacheSeconds=900)](https://github.com/neuraaak/PS7-Core/actions/workflows/02-tag-sync.yml?query=branch%3Amain)
[![linter](https://img.shields.io/badge/linter-PSScriptAnalyzer-5391FE?style=flat&logoColor=white&cacheSeconds=900)](https://github.com/PowerShell/PSScriptAnalyzer)
[![tests](https://img.shields.io/badge/tests-Pester-0A9EDC?style=flat&logoColor=white&cacheSeconds=900)](https://github.com/pester/Pester)

_Reusable PowerShell 7+ module library: runtime guard and logging, console UI, hashing._

Library of reusable PowerShell modules, **PowerShell 7+ only**.

The name states the constraint: this module assumes PS7, and nothing else.
Spectre.Console is used if it is there, without being required. Its twin
[PS5-Core](https://github.com/neuraaak/PS5-Core), for Windows PowerShell 5.1,
lives alongside it with no name or GUID conflict.

## Contents

```txt
PS7-Core/                  the module (target of the installation junction)
├── PS7-Core.psd1/.psm1    meta-module: loads the three submodules
├── PS7-Core.Runtime/      PS7 runtime guard
├── PS7-Core.UI/           console, two backends (Spectre / native)
└── PS7-Core.Crypto/       file and string hashing
tests/                     test suite and interactive test
```

## Requirements

- PowerShell **7.0+** — the only strict requirement.
- [`PwshSpectreConsole`](https://www.powershellgallery.com/packages/PwshSpectreConsole)
  ≥ 2.3.0 — _optional_: `Install-Module -Name PwshSpectreConsole -Scope CurrentUser`

## The two display backends

`PS7-Core.UI` has two interchangeable implementations:

| Backend   | Based on           | Use                           |
| --------- | ------------------ | ----------------------------- |
| `Spectre` | PwshSpectreConsole | rich rendering, live progress |
| `Native`  | pure PowerShell 7  | no external dependency        |

The backend is resolved **once**, by `Initialize-EnhancedUI`, never per call:
the choice depends on the environment, not on the call site. The public
functions therefore expose no backend parameter, and **the calling code is
identical in both modes**.

```powershell
Initialize-EnhancedUI                    # Auto: Spectre if available, native otherwise
Initialize-EnhancedUI -Backend Native    # force native (tests, constrained host)
Initialize-EnhancedUI -Backend Spectre   # clear error if Spectre is missing
```

In `Auto`, falling back to native prints **one line, only once**: the
degradation is never silent. The active backend can be read with
`(Get-UIContext).Backend`.

> **`Get-UIContext` is the only access.** The state lives in a module variable
> that is not exported: `Export-ModuleMember -Variable` does not cross the
> nested-module boundary, so `$UIContext` would exist on the caller's side only
> after a direct import of `PS7-Core.UI`, never after `Import-Module PS7-Core`.
> Rather than an access that works on one side and fails silently on the other,
> there is only one.

**The bars do not behave the same way when they finish**: Spectre leaves its bar
displayed at 100% with its description, `Write-Progress` clears its region and
leaves nothing. Neither is a defect, but a script whose output is read afterwards
will only show a trace of its progress with Spectre.

The native rendering is deliberately **poorer**, not equivalent: aiming for
visual equivalence leads to dead ends already met (a homemade inline bar whose
status lines stick to the progress output). Native progress uses
`Write-Progress` in the `Minimal` view, validated under heavy print load; the
`Write-Header` rule falls back to `-` when the output encoding is not UTF-8.

## Installation

From the [PowerShell Gallery](https://www.powershellgallery.com/packages/PS7-Core):

```powershell
Install-Module -Name PS7-Core -Scope CurrentUser
```

The module is then on `PSModulePath`: `Import-Module PS7-Core` is enough, and a
script can declare its minimum version at the top, with no check after the
import:

```powershell
#Requires -Modules @{ ModuleName = 'PS7-Core'; ModuleVersion = '1.4.1' }
```

### Without access to the PowerShell Gallery

Each [GitHub release](https://github.com/neuraaak/PS7-Core/releases) carries the same
`PS7-Core.<version>.nupkg` package, starting with 1.4.1. The folder it is
downloaded to serves as a local repository (PowerShell 7.4+):

```powershell
Register-PSResourceRepository -Name Local -Uri <folder of the .nupkg> -Trusted
Install-PSResource -Name PS7-Core -Repository Local
```

### From a clone

To develop, or to follow `main`: the consuming project carries its own
installation script, typically a clone outside any synchronized folder, then a
directory junction to `PS7-Core/`, placed where the script lives. This is the
case described in [Usage](#usage).

## Usage

After an installation from the PowerShell Gallery, `Import-Module PS7-Core` is
enough. From a clone, the **parent** folder of `PS7-Core/` first goes on
`PSModulePath`. Either way there is a single import: `NestedModules` loads the
three submodules.

```powershell
$env:PSModulePath += ";<parent folder of PS7-Core>"
Import-Module PS7-Core
```

Importing `PS7-Core.UI` directly also works, but the single import is the
recommended pattern.

> **Pitfall.** After `Import-Module PS7-Core`, the submodules are no longer
> top-level modules: `Get-Module PS7-Core.UI` returns `$null`. To reach them, go
> through
> `(Get-Module PS7-Core).NestedModules | Where-Object Name -eq 'PS7-Core.UI'`.

In a script that uses a clone, pin the version **after** the import:

```powershell
#Requires -Version 7.0

$env:PSModulePath += ";<parent folder of PS7-Core>"
try { Import-Module PS7-Core -ErrorAction Stop }
catch { throw "PS7-Core not found. Run the project's installation script." }

$ps7Core = Get-Module PS7-Core
if ($ps7Core.Version -lt [version]'1.2.1') {
    throw "PS7-Core $($ps7Core.Version) is too old, 1.2.1 or later is required."
}
```

> **With a clone, do not use `#Requires -Modules`.** The directive is evaluated
> _before_ the script body, so before the body has extended `PSModulePath`: with
> a junction link it always fails. The version check is therefore done after the
> import, and **outside the `try`**, otherwise an insufficient version would be
> reported as a module that was not found.

## Exported functions

### PS7-Core.Runtime

| Function             | Role                                                                |
| -------------------- | ------------------------------------------------------------------- |
| `Assert-PowerShell7` | Throws an actionable error if PS < 7.0 (or below `-MinimumVersion`) |

### PS7-Core.UI

| Function                | Role                                                                          |
| ----------------------- | ----------------------------------------------------------------------------- |
| `Initialize-EnhancedUI` | Initializes the console and resolves the backend (`Auto`/`Spectre`/`Native`)  |
| `Write-Header`          | Section header                                                                |
| `Get-UIContext`         | Active backend and initialization state                                       |
| `Write-StatusMessage`   | Typed message (`Info`, `Success`, `Warning`, `Error`, `Skipped`, `Debug`)     |
| `Write-ProgressBar`     | Progress bar                                                                  |
| `Write-Summary`         | End-of-run summary                                                            |
| `Read-Selection`        | Generic checkbox prompt (Spectre), text fallback if the call fails            |
| `Read-FolderSelection`  | Root + direct subfolders, exclusion by name, optional selection               |
| `Start-ProgressScope`   | Switches `Write-ProgressBar`/`Write-StatusMessage` to live Spectre rendering  |
| `Read-Confirmation`     | Yes/no question; returns `-DefaultValue` when input is redirected             |
| `Read-TextInput`        | Reads one line, with `-Default`, `-AllowEmpty` and `-Validate`                |
| `Start-Spinner`         | Activity indicator for work of unknown duration                               |

`Start-ProgressScope` opens a Spectre live region. With the native backend there
is no region to open (`Write-ProgressBar` uses `Write-Progress` directly), but
**it is still a real scope**, invoked through `&` like its Spectre counterpart:
the scope pitfall below therefore behaves identically in both backends, and a
script validated on one behaves the same on the other.

> **Scope pitfall.** The scriptblock passed to `Start-ProgressScope` runs in a
> child scope. Any variable reassigned inside it (`=`, `+=`, `++`) creates a
> local copy that is lost on exit. Mutating an object member
> (`$table[$k] = $v`, `$list.Add(...)`) works. To accumulate, use
> `[System.Collections.Generic.List[object]]` rather than an array and `+=`.
> Interactive prompts must stay **outside** any scope: Spectre cannot nest two
> live regions, and nesting scopes throws an error.

`Start-Spinner` covers the case `Write-ProgressBar` cannot handle: work whose
duration is unknown, so with no percentage to display. The two are mutually
exclusive: Spectre can stack neither a Status in a Progress nor the reverse, and
the refusal is explicit in both directions so that the contract does not depend
on the active backend. The native backend **does not animate** the spinner: it
announces, then runs, as it already does for the progress bar.

#### Prompts without a console

`Read-Confirmation` and `Read-TextInput` cannot block on a host where input is
redirected (CI, pipe, test harness). There is a single rule: **return the
default if there is one, throw otherwise.**

| Call                                               | Redirected input      |
| -------------------------------------------------- | --------------------- |
| `Read-Confirmation -Message m`                     | `$false` (+ warning)  |
| `Read-Confirmation -Message m -DefaultValue $true` | `$true` (+ warning)   |
| `Read-TextInput -Message m -Default d`             | `d` (+ warning)       |
| `Read-TextInput -Message m`                        | **throws**            |

`Read-Confirmation` always has a default, so it never throws: an unattended run
confirms nothing that nobody approved. `Read-TextInput` does not always have
one, and silently returning `''` would let a script carry on with a value nobody
chose. `-Default` is also held to the same rules as typed input: an empty
default without `-AllowEmpty`, or one rejected by `-Validate`, throws rather
than passing unchecked.

There is **no** `-Force` switch: a caller that wants to drive the
non-interactive mode already supplies `-DefaultValue` / `-Default`.

### File logging

Logging is **opt-in**: until `Initialize-Logging` has been called, nothing is
written and no file is created.

```powershell
Import-Module PS7-Core
Initialize-Logging -Path "$env:LOCALAPPDATA\MyScript\run.log"

Write-StatusMessage "Processing started" -Type Info   # displays AND logs
Write-Log -Message "internal detail" -Level Debug     # logs only
```

| Function                                           | Role                                                  |
| -------------------------------------------------- | ----------------------------------------------------- |
| `Initialize-Logging -Path <f> [-MinimumLevel <n>]` | Enables the log. May throw if the path is unusable.   |
| `Write-Log -Message <m> [-Level <n>]`              | Writes one line. Never throws.                        |
| `Get-LogContext`                                   | Current state: `Enabled`, `Path`, `MinimumLevel`.     |

Levels: `Debug` < `Info` (default) < `Warning` < `Error`.

`Write-StatusMessage` and `Write-Header` feed the log automatically.
`Write-ProgressBar` does not: progress would drown the trace.

There is **no rotation**: for one file per run, put a timestamp in `-Path`. A
write failure disables the log and emits a warning, without interrupting the
script.

### PS7-Core.Crypto

| Function               | Role                                 |
| ---------------------- | ------------------------------------ |
| `Get-FileHashExtended` | Hash of a file (SHA256 / SHA1 / MD5) |
| `Get-StringHash`       | Hash of a string                     |
| `Test-FileIntegrity`   | Compares a file to an expected hash  |

## Tests

The CI checks, in one command:

```powershell
pwsh -NoProfile -File scripts/Invoke-Check.ps1
```

The full suite, which is broader, runs separately:

```powershell
pwsh -NoProfile -File tests/Test-PS7Core.ps1
```

```powershell
pwsh -NoProfile -File tests/Test-PS7Core.ps1 -Backend Native
```

### Checking a backend: robustness + rendering

```powershell
pwsh -NoProfile -File tests/Show-UiBackend.Native.ps1
pwsh -NoProfile -File tests/Show-UiBackend.Spectre.ps1
```

Two parts, defined in `tests/UiBackendChecks.ps1`, which both launchers share so
that the backends are measured in exactly the same way and do not drift apart:

- **Robustness** — 27 assertions: invalid arguments, boundary values
  (`Total = 0`, negative or out-of-range `Current`, title wider than the
  console), wrong types, markup injection, parity of the scope pitfall between
  backends. Exit code 1 if a case fails. `-SkipVisual` runs them alone, without
  a terminal. `-Thorough` pushes long inputs to the extreme (4000-character
  message, 400-character title): thorough but noisy, because `Write-SpectreHost`
  writes straight to the console and escapes any stream redirection. The
  renderer is deliberately not neutralized, since checking that it withstands a
  long input is part of the point of the test.
- **Rendering** — output to inspect by eye: the six message types, progress
  alone, progress with interleaved messages (the case that used to corrupt the
  display), two simultaneous bars. `-OnlyVisual` runs only this part.

A redirected shell renders neither `Write-Progress` nor Spectre: the visual part
only makes sense in a **real terminal**.

### Main suite

The suite must pass **in both backends**. `-Backend Native` forces the
dependency-free path even on a machine that has Spectre: it is the only way to
cover it without a dedicated machine, and without this run it would rot silently
until the day it becomes the only one available. Cases that inspect the
internals of one backend are cleanly skipped in the other run.
`tests/Test-ReadFolderSelection.ps1` is a **manual interactive** test: it builds
a throwaway folder tree and launches the real Spectre prompt, which is necessary
because redirected input always makes `Read-SpectreMultiSelection` fall back to
non-interactive mode.

## Versioning

**A single number for the whole library**: the four manifests carry the same
`ModuleVersion` and move together. The submodules never ship on their own (the
junction targets the parent folder and consumers import `PS7-Core`), so a
version of their own would inform nobody and would only drift. `ModuleVersion`
is authoritative: the `.NOTES` blocks no longer carry a number, and the
cumulative history lives only in `ReleaseNotes` of the root manifest.

## Publishing

1. Bump the version of the four manifests in one command:

   ```powershell
   pwsh -NoProfile -File scripts/Update-Version.ps1 -Version 1.5.0
   ```

2. Describe the version in `CHANGELOG.md` and in `ReleaseNotes` of the root
   manifest (displayed by the PowerShell Gallery). CI rejects an omission.
3. Merge into `main`. If the `vX.Y.Z` tag does not exist yet, `02-tag-sync`
   creates it with the GitHub release, then `03-publish` publishes the module to
   the PowerShell Gallery and attaches the `.nupkg` to the release. A merge
   without a version change publishes nothing.

A published version cannot be replaced. Details and failure recovery:
[.github/workflows/README.md](.github/workflows/README.md).

## Adding a function

Update `FunctionsToExport` in the `.psd1` **of the submodule and of the root**,
otherwise the function is not visible on import.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
