<#
    Spectre.Console backend of PS7-Core.UI, built on PwshSpectreConsole.

    ALWAYS dot-sourced by PS7-Core.UI.psm1 when the module loads, even when
    PwshSpectreConsole is missing. Defining these functions costs nothing: only
    their bodies need the library, when called. This is what allows forcing
    either backend from a machine where Spectre is installed, and therefore
    testing the native path without a dedicated machine.
#>

function Test-SpectreAvailable {
    if (Get-Command Write-SpectreHost -ErrorAction SilentlyContinue) {
        return $true
    }

    if (Get-Module -ListAvailable -Name PwshSpectreConsole) {
        Import-Module PwshSpectreConsole -ErrorAction SilentlyContinue
    }

    return [bool](Get-Command Write-SpectreHost -ErrorAction SilentlyContinue)
}

function ConvertTo-SpectreSafeText {
    <#
        Neutralizes Spectre markup in text supplied by the caller. Spectre reads
        `[xxx]` as a style reference: unescaped text containing brackets raises an
        InvalidOperationException ("Could not find color or style") that stops the
        process. Doubling the brackets is the official Spectre.Console escape.
    #>
    param([string]$Text)

    return $Text -replace '\[', '[[' -replace '\]', ']]'
}

function Write-StatusMessageSpectre {
    param(
        [string]$Message,
        [string]$Type
    )

    # Markup is required for color: Write-SpectreHost without [tags] renders plain
    # text. The [ ] of the user content are escaped so as not to break the markup
    # parser.
    $safe = ConvertTo-SpectreSafeText $Message
    $markup = switch ($Type) {
        'Info' { "[cyan]$safe[/]" }
        'Success' { "[green]OK:[/] $safe" }
        'Warning' { "[yellow]WARN:[/] $safe" }
        'Error' { "[red]ERROR:[/] $safe" }
        'Skipped' { "[grey]SKIP:[/] $safe" }
        'Debug' { "[grey]DEBUG:[/] $safe" }
        default { $safe }
    }

    if ($null -ne $script:CurrentProgressContext) {
        # Write-SpectreHost glitches from inside a Spectre live region (checked
        # manually); AnsiConsole.MarkupLine does not.
        [Spectre.Console.AnsiConsole]::MarkupLine($markup)
    }
    else {
        Write-SpectreHost $markup
    }
}

function Write-HeaderSpectre {
    param(
        [string]$Title,
        [string]$Color = 'Cyan'
    )

    try {
        Write-SpectreRule -Title $Title -Color $Color
    }
    catch {
        Write-SpectreHost $Title
    }
}

function Write-ProgressBarSpectre {
    param(
        [string]$Activity,
        [int]$Current,
        [int]$Total,
        [string]$Status,
        [switch]$Completed
    )

    # Only called from inside a Spectre Start-ProgressScope: one task of the live
    # ProgressContext per distinct Activity, so that the bar and the message
    # stream coexist without corrupting the console.
    # The dictionary key stays the raw Activity; only what goes to Spectre is
    # escaped.
    if (-not $script:ProgressTasks.ContainsKey($Activity)) {
        $script:ProgressTasks[$Activity] = $script:CurrentProgressContext.AddTask(
            (ConvertTo-SpectreSafeText $Activity))
    }
    $task = $script:ProgressTasks[$Activity]

    if ($Completed) {
        $task.Value = 100
        $task.StopTask()
        $script:ProgressTasks.Remove($Activity)
        return
    }

    $percentComplete = if ($Total -gt 0) { ($Current / $Total) * 100 } else { 0 }
    $percentComplete = [Math]::Min(100, [Math]::Max(0, $percentComplete))

    # Description is markup, like the label passed to AddTask: without escaping, a
    # -Status "[1/3] project" stops the process.
    $safeActivity = ConvertTo-SpectreSafeText $Activity
    $task.Description = if ($Status) {
        "$safeActivity - $(ConvertTo-SpectreSafeText $Status)"
    }
    else { $safeActivity }
    $task.Value = $percentComplete
}

function Start-ProgressScopeSpectre {
    param(
        [scriptblock]$ScriptBlock
    )

    # Deliberately NO .GetNewClosure(): Spectre invokes this scriptblock from
    # inside its own callback (Progress.Start()), and GetNewClosure() would detach
    # it onto a private copy of the module's $script: variables - writes to
    # $script:CurrentProgressContext would become invisible to Write-ProgressBar /
    # Write-StatusMessage, which read the real module scope (checked empirically).
    # The user scriptblock is therefore stored in a module variable rather than in
    # a capture.
    $script:ActiveScopeScriptBlock = $ScriptBlock

    $wrapped = {
        param([Spectre.Console.ProgressContext]$Context)

        $script:CurrentProgressContext = $Context
        $script:ProgressTasks = @{}
        try {
            & $script:ActiveScopeScriptBlock $Context
        }
        finally {
            $script:CurrentProgressContext = $null
            $script:ProgressTasks = @{}
            $script:ActiveScopeScriptBlock = $null
        }
    }

    return Invoke-SpectreCommandWithProgress -ScriptBlock $wrapped
}

function Read-SelectionSpectre {
    param(
        [object[]]$Items,
        [PSCustomObject[]]$Choices,
        [string]$Message,
        [int]$PageSize
    )

    $selected = @(Read-SpectreMultiSelection -Message $Message `
            -Choices $Choices `
            -ChoiceLabelProperty 'Label' `
            -PageSize $PageSize `
            -AllowEmpty)

    return @(
        foreach ($selection in $selected) {
            # Spectre returns either the choice object (Value property) or the
            # plain label depending on the version: do not assume that .Value
            # exists, otherwise the caller receives null values.
            $valueProperty = $selection.PSObject.Properties['Value']

            if ($null -ne $valueProperty) {
                $valueProperty.Value
                continue
            }

            $matchingChoice = @($Choices | Where-Object { $_.Label -eq [string]$selection } | Select-Object -First 1)

            if ($matchingChoice.Count -eq 1) {
                $matchingChoice[0].Value
            }
            else {
                Write-StatusMessage "Ignored unknown selection: $selection" -Type Warning
            }
        }
    )
}

function Read-ConfirmationSpectre {
    param(
        [string]$Message,
        [bool]$DefaultValue
    )

    return [bool](Read-SpectreConfirm -Message (Get-SpectreEscapedText -Text $Message) `
            -DefaultAnswer $(if ($DefaultValue) { 'y' } else { 'n' }))
}

function Read-TextInputSpectre {
    param(
        [string]$Message,
        [string]$Default,
        [bool]$HasDefault,
        [bool]$AllowEmpty,
        [scriptblock]$Validate
    )

    $escaped = Get-SpectreEscapedText -Text $Message

    while ($true) {
        $params = @{ Message = $escaped }

        if ($HasDefault) { $params['DefaultAnswer'] = $Default }
        if ($AllowEmpty) { $params['AllowEmpty'] = $true }

        $answer = [string](Read-SpectreText @params)

        $rejection = Get-TextInputRejectionNative -Value $answer -AllowEmpty $AllowEmpty -Validate $Validate

        if ($null -eq $rejection) {
            return $answer
        }

        # Read-SpectreText has no validator: prompt again ourselves rather than
        # return a value the caller has already rejected.
        Write-StatusMessage $rejection -Type Warning
    }
}

function Start-SpinnerSpectre {
    param(
        [string]$Message,
        [scriptblock]$ScriptBlock,
        [string]$Spinner
    )

    # Same reason as Start-ProgressScopeSpectre: no .GetNewClosure(), the user
    # scriptblock goes through a module variable so that its writes stay visible
    # from the real module scope.
    $script:ActiveSpinnerScriptBlock = $ScriptBlock

    $wrapped = { & $script:ActiveSpinnerScriptBlock }

    try {
        return Invoke-SpectreCommandWithStatus -ScriptBlock $wrapped `
            -Title (Get-SpectreEscapedText -Text $Message) `
            -Spinner $Spinner
    }
    finally {
        $script:ActiveSpinnerScriptBlock = $null
    }
}
