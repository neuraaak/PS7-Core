# Contributing to PS7-Core

Every contribution goes through a **pull request** to `main`, documentation
included. Only the repository owner can push directly to `main`.

## Getting started

1. Check the existing issues and pull requests. For a significant change,
   discuss the expected behavior before coding it.
2. Create a branch from an up-to-date `main`, limited to a single topic.
3. Install the development tools in PowerShell 7:

   ```powershell
   Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
   Install-Module PSScriptAnalyzer -Scope CurrentUser -Force
   ```

4. Optional: enable the git hooks with [pre-commit](https://pre-commit.com/)
   (`pre-commit install`). They run the same checks as CI.

## Checking

```powershell
pwsh -NoProfile -File scripts/Invoke-Check.ps1
```

This script runs the checks that CI replays; `-Task` runs a single one:

| Task       | Check                                                                    |
| ---------- | ------------------------------------------------------------------------ |
| `Encoding` | UTF-8 BOM on every PowerShell source                                     |
| `Version`  | Same version in the four manifests, `CHANGELOG.md` and `ReleaseNotes`    |
| `Lint`     | PSScriptAnalyzer, fails on `Error` severity                              |
| `Test`     | Pester suite                                                             |

A change in `PS7-Core.UI` is also checked with the full suite, in **both**
backends, from a real terminal:

```powershell
pwsh -NoProfile -File tests/Test-PS7Core.ps1
pwsh -NoProfile -File tests/Test-PS7Core.ps1 -Backend Native
```

To check the package itself (PowerShell 7.4+):

```powershell
pwsh -NoProfile -File scripts/Build-Package.ps1
```

## Project rules

- A public function is added to `FunctionsToExport` of the submodule **and** of
  the root, otherwise it is not visible on import.
- PS7-Core and [PS5-Core](https://github.com/neuraaak/PS5-Core) share the same
  public surface: report any difference between the two in the pull request.
- A bug fix comes with a test that fails without it.
- A behavior change updates the README and `CHANGELOG.md`.

## Opening the pull request

Commit messages follow
[Conventional Commits](https://www.conventionalcommits.org/en/): the release
notes are generated from them. The description states the problem, the proposed
change, how to verify it and the checks that were not run, with the reason.

For a security vulnerability, follow [SECURITY.md](SECURITY.md) instead of
opening a public issue.
