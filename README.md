# PS7-Core

[![PSGallery version](https://img.shields.io/powershellgallery/v/PS7-Core?style=flat&label=PSGallery&logo=powershell&logoColor=white&cacheSeconds=900)](https://www.powershellgallery.com/packages/PS7-Core)
[![PowerShell versions](https://img.shields.io/badge/PowerShell-7%2B-5391FE?style=flat&logo=powershell&logoColor=white&cacheSeconds=900)](https://github.com/PowerShell/PowerShell)
[![License](https://img.shields.io/badge/license-MIT-green?style=flat&logo=github&logoColor=white&cacheSeconds=900)](https://github.com/neuraaak/PS7-Core/blob/main/LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/neuraaak/PS7-Core/02-tag-sync.yml?branch=main&style=flat&label=ci&logo=githubactions&logoColor=white&cacheSeconds=900)](https://github.com/neuraaak/PS7-Core/actions/workflows/02-tag-sync.yml?query=branch%3Amain)
[![linter](https://img.shields.io/badge/linter-PSScriptAnalyzer-5391FE?style=flat&logoColor=white&cacheSeconds=900)](https://github.com/PowerShell/PSScriptAnalyzer)
[![tests](https://img.shields.io/badge/tests-Pester-0A9EDC?style=flat&logoColor=white&cacheSeconds=900)](https://github.com/pester/Pester)

_Reusable PowerShell 7+ module library: runtime guard and logging, console UI, hashing._

Bibliothèque de modules PowerShell réutilisables, **PowerShell 7+ uniquement**.

Le nom porte la contrainte : ce module suppose PS7, et rien d'autre —
Spectre.Console est utilisé s'il est là, sans être requis. Son
jumeau [PS5-Core](https://github.com/neuraaak/PS5-Core), pour Windows PowerShell
5.1, vit à côté sans conflit de nom ni de GUID.

## Contenu

```txt
PS7-Core/                  le module (cible de la jonction d'installation)
├── PS7-Core.psd1/.psm1    méta-module : charge les trois sous-modules
├── PS7-Core.Runtime/      garde d'exécution PS7
├── PS7-Core.UI/           console, deux backends (Spectre / natif)
└── PS7-Core.Crypto/       hachage de fichiers et de chaînes
tests/                     suite de tests et test interactif
```

## Prérequis

- PowerShell **7.0+** — seul prérequis strict.
- [`PwshSpectreConsole`](https://www.powershellgallery.com/packages/PwshSpectreConsole)
  ≥ 2.3.0 — _optionnel_ : `Install-Module -Name PwshSpectreConsole -Scope CurrentUser`

## Les deux backends d'affichage

`PS7-Core.UI` a deux implémentations interchangeables :

| Backend   | Base               | Usage                         |
| --------- | ------------------ | ----------------------------- |
| `Spectre` | PwshSpectreConsole | rendu riche, progression live |
| `Native`  | PowerShell 7 pur   | aucune dépendance externe     |

Le backend est résolu **une fois**, par `Initialize-EnhancedUI`, jamais par
appel : le choix dépend de l'environnement, pas du site d'appel. Les fonctions
publiques n'exposent donc aucun paramètre de backend, et **le code appelant est
identique dans les deux modes**.

```powershell
Initialize-EnhancedUI                    # Auto : Spectre si dispo, natif sinon
Initialize-EnhancedUI -Backend Native    # force le natif (tests, hôte contraint)
Initialize-EnhancedUI -Backend Spectre   # erreur franche si Spectre manque
```

En `Auto`, la bascule vers le natif affiche **une ligne, une seule fois** : la
dégradation n'est jamais silencieuse. Le backend actif se lit par
`(Get-UIContext).Backend`.

> **`Get-UIContext` est le seul accès.** L'état vit dans une variable de
> module qui n'est pas exportée : `Export-ModuleMember -Variable` ne traverse
> pas la frontière de sous-module imbriqué, donc `$UIContext` n'existerait côté
> appelant qu'en import direct de `PS7-Core.UI`, jamais après
> `Import-Module PS7-Core`. Plutôt qu'un accès qui marche d'un côté et échoue en
> silence de l'autre, il n'y en a qu'un.

**Les barres ne se comportent pas pareil en fin de parcours** : Spectre laisse
la sienne affichée à 100 % avec sa description, `Write-Progress` efface sa
région et ne laisse rien. Aucun des deux n'est un défaut — mais un script dont
la sortie est relue après coup n'aura de trace de progression qu'en Spectre.

Le rendu natif est délibérément **plus pauvre**, pas équivalent : viser
l'équivalence visuelle mène aux impasses déjà rencontrées (barre inline maison
dont les lignes de statut se collent à la progression). La progression native
utilise `Write-Progress` en vue `Minimal`, validé sous forte charge
d'impression ; le filet de `Write-Header` retombe sur `-` quand l'encodage de
sortie n'est pas UTF-8.

## Installation

Depuis la [PowerShell Gallery](https://www.powershellgallery.com/packages/PS7-Core) :

```powershell
Install-Module -Name PS7-Core -Scope CurrentUser
```

Le module est alors sur `PSModulePath` : `Import-Module PS7-Core` suffit, et un
script peut déclarer sa version minimale en tête, sans contrôle après l'import :

```powershell
#Requires -Modules @{ ModuleName = 'PS7-Core'; ModuleVersion = '1.4.1' }
```

### Sans accès à la PowerShell Gallery

Chaque [release GitHub](https://github.com/neuraaak/PS7-Core/releases) porte le même package
`PS7-Core.<version>.nupkg`, à partir de la 1.4.1. Le dossier où il est
téléchargé sert de dépôt local (PowerShell 7.4+) :

```powershell
Register-PSResourceRepository -Name Local -Uri <dossier du .nupkg> -Trusted
Install-PSResource -Name PS7-Core -Repository Local
```

### Depuis un clone

Pour développer, ou suivre `main` : le projet consommateur porte son propre
script d'installation — typiquement un clone hors dossier synchronisé, puis une
jonction de répertoire vers `PS7-Core/`, posée à l'emplacement du script. C'est
le cas décrit dans [Utilisation](#utilisation).

## Utilisation

Après une installation depuis la PowerShell Gallery, `Import-Module PS7-Core`
suffit. Depuis un clone, le dossier **parent** de `PS7-Core/` va d'abord sur
`PSModulePath`. Dans les deux cas l'import est unique — `NestedModules` charge les trois sous-modules :

```powershell
$env:PSModulePath += ";<dossier parent de PS7-Core>"
Import-Module PS7-Core
```

Importer `PS7-Core.UI` directement fonctionne aussi, mais l'import unique est
le motif recommandé.

> **Piège.** Après `Import-Module PS7-Core`, les sous-modules ne sont plus des
> modules de premier niveau : `Get-Module PS7-Core.UI` retourne `$null`. Pour
> les atteindre, passer par
> `(Get-Module PS7-Core).NestedModules | Where-Object Name -eq 'PS7-Core.UI'`.

Dans un script qui utilise un clone, épingler la version **après** l'import :

```powershell
#Requires -Version 7.0

$env:PSModulePath += ";<dossier parent de PS7-Core>"
try { Import-Module PS7-Core -ErrorAction Stop }
catch { throw "PS7-Core introuvable. Lancez le script d'installation du projet." }

$ps7Core = Get-Module PS7-Core
if ($ps7Core.Version -lt [version]'1.2.1') {
    throw "PS7-Core $($ps7Core.Version) est trop ancien, 1.2.1 minimum requis."
}
```

> **Avec un clone, n'utilisez pas `#Requires -Modules`.** La directive est évaluée _avant_
> le corps du script, donc avant que celui-ci ait complété `PSModulePath` : avec
> une liaison par jonction elle échoue systématiquement. Le contrôle de version
> se fait donc après l'import, et **hors du `try`** — sinon une version
> insuffisante serait rapportée comme un module introuvable.

## Fonctions exportées

### PS7-Core.Runtime

| Fonction             | Rôle                                                           |
| -------------------- | -------------------------------------------------------------- |
| `Assert-PowerShell7` | Lève une erreur actionnable si PS < 7.0 (ou `-MinimumVersion`) |

### PS7-Core.UI

| Fonction                | Rôle                                                                     |
| ----------------------- | ------------------------------------------------------------------------ |
| `Initialize-EnhancedUI` | Initialise la console et résout le backend (`Auto`/`Spectre`/`Native`)   |
| `Write-Header`          | En-tête de section                                                       |
| `Get-UIContext`         | Backend actif et état d'initialisation                                   |
| `Write-StatusMessage`   | Message typé (`Info`, `Success`, `Warning`, `Error`, `Skipped`, `Debug`) |
| `Write-ProgressBar`     | Barre de progression                                                     |
| `Write-Summary`         | Résumé de fin d'exécution                                                |
| `Read-Selection`        | Invite à cocher générique (Spectre), repli texte si l'appel échoue       |
| `Read-FolderSelection`  | Racine + sous-dossiers directs, exclusion par nom, sélection optionnelle |
| `Start-ProgressScope`   | Bascule `Write-ProgressBar`/`Write-StatusMessage` en rendu Spectre live  |
| `Read-Confirmation`     | Question oui/non ; rend `-DefaultValue` quand l'entrée est redirigée     |
| `Read-TextInput`        | Saisie d'une ligne, avec `-Default`, `-AllowEmpty` et `-Validate`        |
| `Start-Spinner`         | Indicateur d'activité pour un travail de durée inconnue                  |

`Start-ProgressScope` ouvre une région live Spectre. Avec le backend natif il
n'y a pas de région à ouvrir — `Write-ProgressBar` utilise directement
`Write-Progress` — mais **c'est toujours un vrai scope**, invoqué via `&` comme
son homologue Spectre : le piège de portée ci-dessous se comporte donc à
l'identique dans les deux backends, et un script validé sur l'un se comporte
pareil sur l'autre.

> **Piège de scope.** Le scriptblock passé à `Start-ProgressScope` s'exécute
> dans un scope enfant. Toute variable réaffectée dedans (`=`, `+=`, `++`) crée
> une copie locale perdue à la sortie. Muter un membre d'objet
> (`$table[$k] = $v`, `$liste.Add(...)`) fonctionne. Pour accumuler, utiliser
> `[System.Collections.Generic.List[object]]` plutôt qu'un tableau et `+=`.
> Les invites interactives doivent rester **hors** de tout scope : Spectre ne
> sait pas imbriquer deux régions live, et l'imbrication de scopes lève une
> erreur.

`Start-Spinner` couvre le cas que `Write-ProgressBar` ne sait pas traiter : un
travail dont on ignore la durée, donc sans pourcentage à afficher. Les deux
s'excluent mutuellement — Spectre ne sait empiler ni un Status dans un Progress
ni l'inverse, et le refus est explicite dans les deux sens pour que le contrat
ne dépende pas du backend actif. Le backend natif **n'anime pas** le spinner :
il annonce puis exécute, comme il le fait déjà pour la barre de progression.

#### Invites sans console

`Read-Confirmation` et `Read-TextInput` ne peuvent pas bloquer sur un hôte où
l'entrée est redirigée (CI, pipe, harnais de test). La règle est unique :
**rendre le défaut s'il existe, lever sinon.**

| Appel                                              | Entrée redirigée           |
| -------------------------------------------------- | -------------------------- |
| `Read-Confirmation -Message m`                     | `$false` (+ avertissement) |
| `Read-Confirmation -Message m -DefaultValue $true` | `$true` (+ avertissement)  |
| `Read-TextInput -Message m -Default d`             | `d` (+ avertissement)      |
| `Read-TextInput -Message m`                        | **lève**                   |

`Read-Confirmation` a toujours un défaut, donc ne lève jamais : une exécution
sans surveillance ne confirme rien que personne n'a approuvé. `Read-TextInput`
n'en a pas toujours, et rendre `''` en silence laisserait un script continuer
avec une valeur que personne n'a choisie. `-Default` est d'ailleurs soumis aux
mêmes règles qu'une saisie : un défaut vide sans `-AllowEmpty`, ou refusé par
`-Validate`, lève plutôt que de passer sans contrôle.

Il n'y a **pas** de commutateur `-Force` : l'appelant qui veut piloter le mode
non interactif fournit déjà `-DefaultValue` / `-Default`.

### Logging fichier

Le logging est **opt-in** : tant que `Initialize-Logging` n'a pas été
appelé, rien n'est écrit et aucun fichier n'est créé.

```powershell
Import-Module PS7-Core
Initialize-Logging -Path "$env:LOCALAPPDATA\MonScript\run.log"

Write-StatusMessage "Traitement démarré" -Type Info   # affiche ET logue
Write-Log -Message "détail interne" -Level Debug      # logue seulement
```

| Fonction                                           | Rôle                                                     |
| -------------------------------------------------- | -------------------------------------------------------- |
| `Initialize-Logging -Path <f> [-MinimumLevel <n>]` | Active le log. Peut lever si le chemin est inutilisable. |
| `Write-Log -Message <m> [-Level <n>]`              | Écrit une ligne. Ne lève jamais.                         |
| `Get-LogContext`                                   | État courant : `Enabled`, `Path`, `MinimumLevel`.        |

Niveaux : `Debug` < `Info` (défaut) < `Warning` < `Error`.

`Write-StatusMessage` et `Write-Header` alimentent le log automatiquement.
`Write-ProgressBar` non : la progression noierait la trace.

Il n'y a **pas de rotation** : pour un fichier par exécution, mettre un
horodatage dans le `-Path`. Un échec d'écriture désactive le log et émet un
avertissement, sans interrompre le script.

### PS7-Core.Crypto

| Fonction               | Rôle                                    |
| ---------------------- | --------------------------------------- |
| `Get-FileHashExtended` | Hash d'un fichier (SHA256 / SHA1 / MD5) |
| `Get-StringHash`       | Hash d'une chaîne                       |
| `Test-FileIntegrity`   | Compare un fichier à un hash attendu    |

## Tests

Les contrôles de la CI, en une commande :

```powershell
pwsh -NoProfile -File scripts/Invoke-Check.ps1
```

La suite complète, plus large, se lance à part :

```powershell
pwsh -NoProfile -File tests/Test-PS7Core.ps1
```

```powershell
pwsh -NoProfile -File tests/Test-PS7Core.ps1 -Backend Native
```

### Contrôle d'un backend : robustesse + rendu

```powershell
pwsh -NoProfile -File tests/Show-UiBackend.Native.ps1
pwsh -NoProfile -File tests/Show-UiBackend.Spectre.ps1
```

Deux volets, définis dans `tests/UiBackendChecks.ps1` — partagé par les deux
lanceurs, pour que les backends soient mesurés exactement pareil et ne dérivent
pas l'un de l'autre :

- **Robustesse** — 27 assertions : arguments invalides, valeurs limites
  (`Total = 0`, `Current` négatif ou hors borne, titre plus large que la
  console), mauvais types, injection de markup, parité du piège de portée entre
  backends. Sortie 1 si un cas échoue. `-SkipVisual` les exécute seules, sans
  terminal. `-Thorough` pousse les entrées longues à l'extrême (message de
  4000 caractères, titre de 400) : couvrant mais bruyant, car `Write-SpectreHost`
  écrit droit sur la console et échappe à toute redirection de flux — le moteur
  de rendu n'est délibérément pas neutralisé, vérifier qu'il encaisse une entrée
  longue faisant partie de l'intérêt du test.
- **Rendu** — sortie à inspecter à l'œil : les six types de message, une
  progression seule, une progression avec messages entrelacés (le cas qui
  corrompait l'affichage), deux barres simultanées. `-OnlyVisual` s'y limite.

Un shell redirigé ne rend ni `Write-Progress` ni Spectre : le volet visuel n'a
de sens que dans un **vrai terminal**.

### Suite principale

La suite doit passer **dans les deux backends**. `-Backend Native` force le
chemin sans dépendance même sur une machine qui a Spectre : c'est la seule
façon de le couvrir sans machine dédiée, et sans cette passe il pourrirait en
silence jusqu'au jour où il devient le seul disponible. Les cas qui inspectent
des internes propres à un backend sont ignorés proprement dans l'autre passe. `tests/Test-ReadFolderSelection.ps1` est un test **manuel
interactif** : il construit une arborescence jetable et lance la vraie invite
Spectre, nécessaire parce qu'une entrée redirigée fait toujours tomber
`Read-SpectreMultiSelection` en mode non interactif.

## Versionnage

**Un seul numéro pour toute la bibliothèque** : les quatre manifestes portent le
même `ModuleVersion` et bougent ensemble. Les sous-modules ne s'expédient jamais
seuls — la jonction cible le dossier parent et le consommateur importe
`PS7-Core` — donc une version propre à chacun ne renseignerait personne et ne
ferait que dériver. `ModuleVersion` fait foi : les blocs `.NOTES` ne portent
plus de numéro, et l'historique cumulatif vit dans le seul `ReleaseNotes` du
manifeste racine.

## Publication

1. Monter la version des quatre manifestes en une commande :

   ```powershell
   pwsh -NoProfile -File scripts/Update-Version.ps1 -Version 1.5.0
   ```

2. Décrire la version dans `CHANGELOG.md` et dans `ReleaseNotes` du manifeste
   racine (affiché par la PowerShell Gallery). La CI refuse un oubli.
3. Fusionner sur `main`. Si le tag `vX.Y.Z` n'existe pas encore, `02-tag-sync`
   le crée avec la release GitHub, puis `03-publish` publie le module sur la
   PowerShell Gallery et joint le `.nupkg` à la release. Une fusion sans
   changement de version ne publie rien.

Une version publiée ne peut pas être remplacée. Détails et reprise sur échec :
[.github/workflows/README.md](.github/workflows/README.md).

## Ajouter une fonction

Mettre à jour `FunctionsToExport` du `.psd1` **du sous-module et de la
racine** — sinon la fonction n'est pas visible à l'import.

## Contribuer

Voir [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE)
