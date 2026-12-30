<#
.SYNOPSIS
    Generates the Get-Help files PSTkUI\<culture>\PSTkUI-help.xml (for developers).
.DESCRIPTION
    English comes from the comment-based help in PSTkUI\Functions. Other languages come from tools\help\<culture>.ps1.
    Run this after changing the help or the parameters of a function.
    Fails if a translation is missing or refers to something that does not exist.
#>
[CmdletBinding()]
# The tests write to another folder to check whether the help is up to date.
param([string]$Destination = (Join-Path (Split-Path $PSScriptRoot -Parent) 'PSTkUI'))
$ErrorActionPreference = 'Stop'
$moduleRoot = Join-Path (Split-Path $PSScriptRoot -Parent) 'PSTkUI'
$module = Import-Module (Join-Path $moduleRoot 'PSTkUI.psd1') -Force -PassThru
$problems = New-Object System.Collections.ArrayList
$common = [System.Management.Automation.PSCmdlet]::CommonParameters

function Format-Paragraph([string]$Text) {
    foreach ($line in $Text.Trim() -split '\r?\n') { "<maml:para>$([Security.SecurityElement]::Escape($line.Trim()))</maml:para>" }
}

# Reads the comment-based help of a function.
function Get-SourceHelp($Command) {
    $content = $Command.ScriptBlock.Ast.GetHelpContent()
    $parameters = @{}
    foreach ($key in $content.Parameters.Keys) { $parameters[$key] = $content.Parameters[$key].Trim() }
    @{
        Synopsis    = $content.Synopsis.Trim()
        Description = $content.Description.Trim()
        Parameter   = $parameters
        Example     = @($content.Examples | ForEach-Object { $_.Trim() })
        Link        = @($content.Links | ForEach-Object { $_.Trim() })
    }
}

# Replaces the texts with their translation. Examples without a translation are kept as they are.
function Get-TranslatedHelp($Command, $Source, $Data) {
    $name = $Command.Name
    if ($Data.Widget.Synopsis.ContainsKey($name)) {
        $entry = @{ Synopsis = $Data.Widget.Synopsis[$name]; Description = $Data.Widget.Description; Parameter = $Data.Widget.Parameter }
    }
    elseif ($Data.Function.ContainsKey($name)) { $entry = $Data.Function[$name] }
    else { $null = $problems.Add("$name is not translated."); return $Source }

    $own = if ($entry.ContainsKey('Parameter')) { $entry.Parameter } else { @{} }
    foreach ($key in $own.Keys) {
        if (-not $Source.Parameter.ContainsKey($key)) { $null = $problems.Add("${name}: unknown parameter $key") }
    }
    $parameters = @{}
    foreach ($key in $Source.Parameter.Keys) {
        if ($own.ContainsKey($key)) { $parameters[$key] = $own[$key] }
        elseif ($Data.CommonParameter.ContainsKey($key)) { $parameters[$key] = $Data.CommonParameter[$key] }
        else { $null = $problems.Add("${name}: parameter $key is not translated.") }
    }
    @{
        Synopsis    = $entry.Synopsis
        Description = $entry.Description
        Parameter   = $parameters
        Example     = if ($entry.ContainsKey('Example')) { $entry.Example } else { $Source.Example }
        Link        = $Source.Link
    }
}

function Format-Parameter($Parameter, [string]$Description, [switch]$Syntax) {
    $position = if ($Parameter.Position -ge 0) { "$($Parameter.Position)" } else { 'named' }
    $pipeline = if ($Parameter.ValueFromPipeline) { 'True (ByValue)' } else { 'False' }
    $aliases = if ($Parameter.Aliases.Count) { $Parameter.Aliases -join ', ' } else { 'none' }
    $type = $Parameter.ParameterType
    '<command:parameter required="{0}" variableLength="false" globbing="false" pipelineInput="{1}" position="{2}" aliases="{3}">' -f
        "$($Parameter.IsMandatory)".ToLowerInvariant(), $pipeline, $position, $aliases
    "<maml:name>$($Parameter.Name)</maml:name>"
    if ($Description) { "<maml:description>$(-join (Format-Paragraph $Description))</maml:description>" }
    $set = $Parameter.Attributes | Where-Object { $_ -is [ValidateSet] }
    if ($set) {
        '<command:parameterValueGroup>' + (-join ($set.ValidValues | ForEach-Object {
                    "<command:parameterValue required=`"false`" variableLength=`"false`">$_</command:parameterValue>" })) + '</command:parameterValueGroup>'
    }
    if ($type -ne [switch] -and -not ($Syntax -and $set)) {
        "<command:parameterValue required=`"true`" variableLength=`"false`">$($type.Name)</command:parameterValue>"
    }
    if (-not $Syntax) { "<dev:type><maml:name>$($type.FullName)</maml:name></dev:type>" }
    '</command:parameter>'
}

function Format-Command($Command, $Help) {
    $verb, $noun = $Command.Name.Split('-')
    '<command:command xmlns:maml="http://schemas.microsoft.com/maml/2004/10" xmlns:command="http://schemas.microsoft.com/maml/dev/command/2004/10" xmlns:dev="http://schemas.microsoft.com/maml/dev/2004/10">'
    "<command:details><command:name>$($Command.Name)</command:name><command:verb>$verb</command:verb><command:noun>$noun</command:noun>"
    "<maml:description>$(-join (Format-Paragraph $Help.Synopsis))</maml:description></command:details>"
    "<maml:description>$(-join (Format-Paragraph $Help.Description))</maml:description>"

    '<command:syntax>'
    foreach ($set in $Command.ParameterSets) {
        "<command:syntaxItem><maml:name>$($Command.Name)</maml:name>"
        # Parameters with a position come first, as in the output of Get-Command -Syntax.
        $parameters = @($set.Parameters | Where-Object { $common -notcontains $_.Name })
        foreach ($parameter in @($parameters | Where-Object Position -ge 0 | Sort-Object Position) + @($parameters | Where-Object Position -lt 0)) {
            Format-Parameter $parameter -Syntax
        }
        '</command:syntaxItem>'
    }
    '</command:syntax>'

    # Tk options (dynamic parameters) are only listed in the syntax. The Tk manual documents them.
    '<command:parameters>'
    foreach ($ast in $Command.ScriptBlock.Ast.Body.ParamBlock.Parameters) {
        $name = $ast.Name.VariablePath.UserPath
        if (-not $Help.Parameter.ContainsKey($name)) { $null = $problems.Add("$($Command.Name): parameter $name is not documented."); continue }
        $parameter = $Command.ParameterSets | ForEach-Object { $_.Parameters } | Where-Object Name -eq $name | Select-Object -First 1
        Format-Parameter $parameter $Help.Parameter[$name]
    }
    '</command:parameters>'

    if ($Command.OutputType.Count) {
        '<command:returnValues>'
        foreach ($type in $Command.OutputType) { "<command:returnValue><dev:type><maml:name>$($type.Name)</maml:name></dev:type></command:returnValue>" }
        '</command:returnValues>'
    }
    '<command:examples>'
    $number = 0
    foreach ($example in $Help.Example) {
        $number++
        "<command:example><maml:title>-------------------------- $number --------------------------</maml:title>"
        "<dev:code>$([Security.SecurityElement]::Escape(($example -replace '\r?\n', "`n")))</dev:code></command:example>"
    }
    '</command:examples>'
    '<command:relatedLinks>'
    foreach ($link in $Help.Link) { "<maml:navigationLink><maml:linkText></maml:linkText><maml:uri>$link</maml:uri></maml:navigationLink>" }
    '</command:relatedLinks>'
    '</command:command>'
}

$translations = @{ 'en-US' = $null }
foreach ($file in Get-ChildItem -Path (Join-Path $PSScriptRoot 'help') -Filter *.ps1) { $translations[$file.BaseName] = & $file.FullName }

# Unlike $module.ExportedFunctions, Get-Command includes the dynamic parameters.
$commands = Get-Command -Module $module.Name | Sort-Object Name
$documents = @{}
foreach ($culture in $translations.Keys) {
    $lines = @(
        '<?xml version="1.0" encoding="utf-8"?>'
        '<!-- Generated by tools\Update-Help.ps1. Do not edit. -->'
        '<helpItems schema="maml" xmlns="http://msh">'
        foreach ($command in $commands) {
            $help = Get-SourceHelp $command
            if ($translations[$culture]) { $help = Get-TranslatedHelp $command $help $translations[$culture] }
            Format-Command $command $help
        }
        '</helpItems>'
    )
    $documents[$culture] = $lines -join "`n"
    $null = [xml]$documents[$culture]
}
if ($problems.Count) { throw ($problems -join "`n") }

foreach ($culture in $documents.Keys) {
    $folder = New-Item -ItemType Directory -Force -Path (Join-Path $Destination $culture)
    $path = Join-Path $folder.FullName 'PSTkUI-help.xml'
    [IO.File]::WriteAllText($path, $documents[$culture] + "`n", (New-Object System.Text.UTF8Encoding($false)))
    "Updated: $path"
}
