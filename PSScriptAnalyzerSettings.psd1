<#
    PSScriptAnalyzer configuration for PS7-Core.

    Detected automatically by the VS Code PowerShell extension: it is the default
    value of `powershell.scriptAnalysis.settingsPath`, provided THIS folder is
    opened as the workspace root. If the open workspace is E:\dev\powershell
    (both repositories at once), point to it explicitly:

        "powershell.scriptAnalysis.settingsPath": "PS7-Core/PSScriptAnalyzerSettings.psd1"

    The same file drives formatting: the PSPlaceOpenBrace rules and the like are
    the ones applied by both `Invoke-Formatter` AND the extension's formatter,
    which keeps manual formatting from diverging from what the lint checks.

    Chosen style: Stroustrup (opening brace at the end of the line, `else` and
    `catch` on their own line), 4 spaces. This is not a matter of taste: it is
    what all the code in this repository already does.

    Twin: PS5-Core/PSScriptAnalyzerSettings.psd1. Since the switch to a BOM
    everywhere, PSUseBOMForUnicodeEncodedFile is enabled here too.
#>

@{
    # The default rules, minus the exclusions below.
    IncludeDefaultRules = $true

    ExcludeRules        = @(
        # This library IS a console display layer: Write-Host is the tool here,
        # not a flaw. 84 occurrences, all deliberate.
        'PSAvoidUsingWriteHost',

        # `Start-ProgressScope` / `Start-Spinner` open a display region and alter
        # no system state: -WhatIf would have nothing to announce. The verb
        # triggers the rule, not the behavior.
        'PSUseShouldProcessForStateChangingFunctions',

        # Information severity, and triggers on functions whose return type is
        # already documented in the help.
        'PSUseOutputTypeCorrectly',

        # Only reports helpers internal to the test harnesses (Test-Throws,
        # Test-Rejects, Invoke-RobustnessChecks): renaming them would hurt test
        # readability without bringing anything to the public surface, the only
        # one this rule usefully protects.
        'PSUseSingularNouns',

        # Verified false positive: `Get-Command Write-Log` returns NOTHING in a
        # fresh `pwsh -NoProfile`. The rule's database references a cmdlet from a
        # Windows module that is absent here.
        'PSAvoidOverwritingBuiltInCmdlets'
    )

    # Deliberately LEFT ENABLED, even though they report findings today:
    #   PSAvoidUsingEmptyCatchBlock       the empty catch blocks here are
    #                                     deliberate, but the rule also catches
    #                                     real oversights - noise is the price of
    #                                     the safety net.
    #   PSAvoidUsingBrokenHashAlgorithms  MD5 is supported on purpose by the
    #                                     hashing library; the security signal
    #                                     remains useful.
    #   PSReviewUnusedParameter           has already found a truly dead parameter
    #                                     (Read-SelectionSpectre -Items).

    Rules               = @{

        # --- Formatting: braces -----------------------------------------
        # OnSameLine + NewLineAfter on the closing brace = Stroustrup. In OTBS,
        # `else` would move up against the closing brace, which this repository
        # does not do.
        PSPlaceOpenBrace           = @{
            Enable             = $true
            OnSameLine         = $true
            NewLineAfter       = $true
            IgnoreOneLineBlock = $true
        }

        PSPlaceCloseBrace          = @{
            Enable             = $true
            NewLineAfter       = $true
            IgnoreOneLineBlock = $true
            NoEmptyLineBefore  = $false
        }

        # --- Formatting: indentation and spaces -------------------------
        PSUseConsistentIndentation = @{
            Enable              = $true
            Kind                = 'space'
            IndentationSize     = 4
            PipelineIndentation = 'IncreaseIndentationForFirstPipeline'
        }

        PSUseConsistentWhitespace  = @{
            Enable          = $true
            CheckInnerBrace = $true
            CheckOpenBrace  = $true
            CheckOpenParen  = $true
            CheckPipe       = $true
            CheckSeparator  = $true

            # $false, and this is NOT an oversight: CheckOperator requires a single
            # space around `=`, which undoes the alignment that
            # PSAlignAssignmentStatement sets just below. The two rules contradict
            # each other; this repository aligns, so this one yields.
            CheckOperator   = $false
        }

        # The hashtables of this repository are aligned on the `=` (see
        # $script:UIContext): the rule maintains that alignment instead of undoing
        # it on every format.
        PSAlignAssignmentStatement = @{
            Enable         = $true
            CheckHashtable = $true
        }

        # Disabled: the rule asks to rewrite the `-eq` operator as `EQ`, which is
        # not a casing fix but a known defect of its implementation.
        PSUseCorrectCasing         = @{
            Enable = $false
        }
    }
}
