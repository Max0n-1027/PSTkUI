# ttk styles and themes

function Set-TtkStyle {
    <#
    .SYNOPSIS
        Changes the appearance of ttk widgets. Equivalent of ttk.Style in tkinter.
    .DESCRIPTION
        A standard style name such as 'TButton' affects every widget of that type.
        A name such as 'Big.TButton' only affects widgets created with -Style 'Big.TButton'.
        The vista theme, the default on Windows, ignores some settings such as button background colors.
        Use the clam theme to change colors.
    .PARAMETER Name
        Style name.
    .PARAMETER Option
        Settings that always apply.
    .PARAMETER Map
        Settings per state, written as @(state, value, state, value, ...). Earlier entries take precedence.
    .PARAMETER Master
        A widget of the target window. If omitted, the first window created is used.
    .EXAMPLE
        Set-TtkStyle 'Big.TButton' -Option @{ font = @('Segoe UI', 14); padding = 10 }
        New-TtkButton $root -Text 'Big button' -Style 'Big.TButton' | Set-TkPack
    .EXAMPLE
        Set-TtkTheme clam
        Set-TtkStyle 'TButton' -Map @{ background = @('pressed', 'navy', 'active', 'skyblue') }
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Name,
        [System.Collections.IDictionary]$Option,
        [System.Collections.IDictionary]$Map,
        [PSTkUI.TkWidget]$Master
    )
    try {
        $app = (Resolve-TkMaster $Master).App
        foreach ($setting in @(@('configure', $Option), @('map', $Map))) {
            if (-not $setting[1]) { continue }
            $words = @('ttk::style', $setting[0], $Name)
            foreach ($entry in $setting[1].GetEnumerator()) {
                $words += '-' + "$($entry.Key)".TrimStart('-').ToLowerInvariant()
                $words += , $entry.Value
            }
            [void]$app.Call([object[]]$words)
        }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Get-TtkTheme {
    <#
    .SYNOPSIS
        Returns the name of the current ttk theme.
    .DESCRIPTION
        With -ListAvailable, returns the names of all themes instead.
    .PARAMETER ListAvailable
        Returns the names of all available themes.
    .PARAMETER Master
        A widget of the target window. If omitted, the first window created is used.
    .EXAMPLE
        Get-TtkTheme -ListAvailable
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([string])]
    param(
        [switch]$ListAvailable,
        [PSTkUI.TkWidget]$Master
    )
    try {
        $app = (Resolve-TkMaster $Master).App
        if ($ListAvailable) { $app.CallList('ttk::style', 'theme', 'names') | Sort-Object }
        else { $app.Call('ttk::style', 'theme', 'use') }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Set-TtkTheme {
    <#
    .SYNOPSIS
        Changes the theme of the ttk widgets.
    .DESCRIPTION
        Widgets that already exist are updated as well.
    .PARAMETER Name
        Theme name.
    .PARAMETER Master
        A widget of the target window. If omitted, the first window created is used.
    .EXAMPLE
        Set-TtkTheme clam
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Name,
        [PSTkUI.TkWidget]$Master
    )
    try { [void](Resolve-TkMaster $Master).App.Call('ttk::style', 'theme', 'use', $Name) }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}
