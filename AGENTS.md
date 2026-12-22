# AGENTS.md — PS7-Core

Fichier de référence pour les agents IA travaillant sur ce dépôt.
Lire entièrement avant toute modification.

## Identité du projet

| Champ          | Valeur                                                    |
| -------------- | --------------------------------------------------------- |
| **Nom**        | PS7-Core                                                  |
| **Version**    | `ModuleVersion` de `PS7-Core/PS7-Core.psd1`               |
| **PowerShell** | 7.0+ uniquement (édition Core) |
| **Licence**    | MIT                                                       |
| **PSGallery**  | <https://www.powershellgallery.com/packages/PS7-Core>     |
| **Jumeau**     | <https://github.com/neuraaak/PS5-Core>                    |

## Architecture

```text
PS7-Core/                  méta-module publié, charge les trois sous-modules
├── PS7-Core.Runtime/      garde de version, journalisation fichier
├── PS7-Core.UI/           console : backends `Spectre` et `Native`
└── PS7-Core.Crypto/       hachage de fichiers et de chaînes
scripts/                   contrôles, construction du package, version
tests/                     Pester (*.Tests.ps1) et scripts manuels
```

Le README explique les choix de conception. Le lire avant de les remettre en
cause : plusieurs « simplifications » évidentes y sont écartées, avec la raison.

## Commandes

```powershell
pwsh -NoProfile -File scripts/Invoke-Check.ps1      # tous les contrôles de la CI
pwsh -NoProfile -File scripts/Build-Package.ps1     # construit et vérifie le package
```

## Conventions

- Sources PowerShell en UTF-8 **avec BOM** et CRLF.
- Style Stroustrup, 4 espaces (`PSScriptAnalyzerSettings.psd1`).
- `FunctionsToExport` se met à jour dans le sous-module **et** à la racine.
- Surface publique identique à celle de PS5-Core, au nom du garde près.
- Aucune dépendance obligatoire.
- Commits : [Conventional Commits](https://www.conventionalcommits.org/fr/),
  en minuscules, `type(scope): message`.

## À ne pas faire sans accord explicite

- Monter `ModuleVersion` : fusionnée sur `main`, une nouvelle version est
  publiée sur la PowerShell Gallery, où elle ne peut plus être remplacée.
- Modifier les workflows, déplacer un tag ou forcer un push.
- Ajouter une dépendance ou retirer une fonction exportée.
