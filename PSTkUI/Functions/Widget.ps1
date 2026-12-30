# The New-Tk* and New-Ttk* functions. They only differ in the widget type, so they share one template.

# Completion candidates for options with a fixed set of values
$script:OptionValue = @{
    Anchor     = 'n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw', 'center'
    Compound   = 'none', 'text', 'image', 'left', 'right', 'top', 'bottom', 'center'
    Cursor     = 'arrow', 'hand2', 'ibeam', 'crosshair', 'watch', 'wait', 'fleur', 'question_arrow', 'no', 'sb_h_double_arrow', 'sb_v_double_arrow'
    Justify    = 'left', 'center', 'right'
    LabelAnchor = 'nw', 'n', 'ne', 'en', 'e', 'es', 'se', 's', 'sw', 'ws', 'w', 'wn'
    Mode       = 'determinate', 'indeterminate'
    Orient     = 'horizontal', 'vertical'
    Relief     = 'flat', 'raised', 'sunken', 'ridge', 'groove', 'solid'
    SelectMode = 'browse', 'extended', 'single', 'multiple', 'none'
    State      = 'normal', 'disabled', 'readonly', 'active', 'hidden'
    Validate   = 'none', 'key', 'focus', 'focusin', 'focusout', 'all'
    Wrap       = 'none', 'char', 'word'
}

# Exposes the options of the bundled Tk as parameters.
function New-TkOptionParameter([string]$Type) {
    $dictionary = New-Object System.Management.Automation.RuntimeDefinedParameterDictionary
    foreach ($name in $script:WidgetData.Option[$Type].Split(' ')) {
        $attributes = New-Object 'System.Collections.ObjectModel.Collection[System.Attribute]'
        $attributes.Add((New-Object System.Management.Automation.ParameterAttribute))
        $alias = $script:WidgetData.Alias[$name.ToLowerInvariant()]
        if ($alias) { $attributes.Add((New-Object System.Management.Automation.AliasAttribute $alias)) }
        if ($script:OptionValue.ContainsKey($name)) {
            $attributes.Add((New-Object System.Management.Automation.ArgumentCompleterAttribute (Get-TkOptionCompleter $name)))
        }
        $dictionary.Add($name, (New-Object System.Management.Automation.RuntimeDefinedParameter $name, ([object]), $attributes))
    }
    $dictionary
}

$script:OptionCompleter = @{}
function Get-TkOptionCompleter([string]$Name) {
    if (-not $script:OptionCompleter.ContainsKey($Name)) {
        $values = $script:OptionValue[$Name]
        $script:OptionCompleter[$Name] = {
            param($CommandName, $ParameterName, $WordToComplete)
            $values | Where-Object { $_ -like "$WordToComplete*" }
        }.GetNewClosure()
    }
    $script:OptionCompleter[$Name]
}

function New-TkWidgetCore([string]$Type, [System.Collections.IDictionary]$Bound) {
    $options = [ordered]@{}
    foreach ($key in $Bound.Keys) {
        if ('Master', 'Name', 'Option' -contains $key) { continue }
        if ([System.Management.Automation.PSCmdlet]::CommonParameters -contains $key) { continue }
        $options[$key.ToLowerInvariant()] = $Bound[$key]
    }
    if ($Bound['Option']) {
        foreach ($entry in $Bound['Option'].GetEnumerator()) { $options["$($entry.Key)".TrimStart('-').ToLowerInvariant()] = $entry.Value }
    }
    [PSTkUI.TkWidget]::Create((Resolve-TkMaster $Bound['Master']), $Type, $Bound['Name'], $options)
}

$script:WidgetTemplate = @'
function New-{Noun} {
    <#
    .SYNOPSIS
        {Synopsis}
    .DESCRIPTION
        The widget is not visible until it is placed with Set-TkPack, Set-TkGrid or Set-TkPlace.
        The parameters have the same names as the Tk options. See the Tk manual under the related links for their meaning.
    .PARAMETER Master
        The parent widget. If omitted, the first root window created is used.
    .PARAMETER Name
        Name of the widget. Generated if omitted.
    .PARAMETER Option
        A hashtable of options, such as @{ text = 'OK'; width = 10 }.
    .LINK
        https://www.tcl-lang.org/man/tcl8.6/TkCmd/{Page}.htm
    .EXTERNALHELP PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.{Class}])]
    param(
        [Parameter(Position = 0)]
        [PSTkUI.TkWidget]$Master,
        [string]$Name,
        [System.Collections.IDictionary]$Option
    )
    dynamicparam { New-TkOptionParameter '{Type}' }
    end {
        try { New-TkWidgetCore '{Type}' $PSBoundParameters }
        catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
    }
}
'@

$widgetDefinitions = @(
    # Function name, Tcl command, returned type, synopsis
    , @('TkButton', 'button', 'TkButton', 'Creates a button.')
    , @('TkCanvas', 'canvas', 'TkCanvas', 'Creates a canvas for drawing shapes and images.')
    , @('TkCheckbutton', 'checkbutton', 'TkButton', 'Creates a check box.')
    , @('TkEntry', 'entry', 'TkEntry', 'Creates a single-line text field.')
    , @('TkFrame', 'frame', 'TkWidget', 'Creates a frame that groups other widgets.')
    , @('TkLabel', 'label', 'TkWidget', 'Creates a label that shows text or an image.')
    , @('TkLabelFrame', 'labelframe', 'TkWidget', 'Creates a frame with a caption.')
    , @('TkListbox', 'listbox', 'TkListbox', 'Creates a list box.')
    , @('TkMenu', 'menu', 'TkMenu', 'Creates a menu. To use it as a menu bar, call $root.Configure(@{ menu = $menu }).')
    , @('TkMenubutton', 'menubutton', 'TkWidget', 'Creates a button that opens a menu.')
    , @('TkMessage', 'message', 'TkWidget', 'Creates a text display that wraps lines automatically.')
    , @('TkPanedWindow', 'panedwindow', 'TkPanedWindow', 'Creates an area divided by borders that can be dragged.')
    , @('TkRadiobutton', 'radiobutton', 'TkButton', 'Creates a radio button.')
    , @('TkScale', 'scale', 'TkScale', 'Creates a slider for choosing a number.')
    , @('TkScrollbar', 'scrollbar', 'TkScrollbar', 'Creates a scrollbar. Use Connect-TkScrollbar to connect it to another widget.')
    , @('TkSpinbox', 'spinbox', 'TkSpinbox', 'Creates a text field with up and down buttons.')
    , @('TkText', 'text', 'TkText', 'Creates a multi-line text editor.')
    , @('TkToplevel', 'toplevel', 'TkToplevel', 'Creates an additional window. It appears immediately and does not need to be placed.')
    , @('TtkButton', 'ttk::button', 'TkButton', 'Creates a themed button.')
    , @('TtkCheckbutton', 'ttk::checkbutton', 'TkButton', 'Creates a themed check box.')
    , @('TtkCombobox', 'ttk::combobox', 'TtkCombobox', 'Creates a text field with a drop-down list (combo box).')
    , @('TtkEntry', 'ttk::entry', 'TkEntry', 'Creates a themed single-line text field.')
    , @('TtkFrame', 'ttk::frame', 'TkWidget', 'Creates a themed frame.')
    , @('TtkLabel', 'ttk::label', 'TkWidget', 'Creates a themed label.')
    , @('TtkLabelFrame', 'ttk::labelframe', 'TkWidget', 'Creates a themed frame with a caption.')
    , @('TtkMenubutton', 'ttk::menubutton', 'TkWidget', 'Creates a themed button that opens a menu.')
    , @('TtkNotebook', 'ttk::notebook', 'TtkNotebook', 'Creates an area with tabs.')
    , @('TtkPanedWindow', 'ttk::panedwindow', 'TkPanedWindow', 'Creates a themed area divided by borders that can be dragged.')
    , @('TtkProgressbar', 'ttk::progressbar', 'TtkProgressbar', 'Creates a progress bar.')
    , @('TtkRadiobutton', 'ttk::radiobutton', 'TkButton', 'Creates a themed radio button.')
    , @('TtkScale', 'ttk::scale', 'TkScale', 'Creates a themed slider.')
    , @('TtkScrollbar', 'ttk::scrollbar', 'TkScrollbar', 'Creates a themed scrollbar.')
    , @('TtkSeparator', 'ttk::separator', 'TkWidget', 'Creates a separator line.')
    , @('TtkSizegrip', 'ttk::sizegrip', 'TkWidget', 'Creates a grip for resizing the window.')
    , @('TtkSpinbox', 'ttk::spinbox', 'TkSpinbox', 'Creates a themed text field with up and down buttons.')
    , @('TtkTreeview', 'ttk::treeview', 'TtkTreeview', 'Creates a list that shows a table or a hierarchy.')
)

$source = foreach ($definition in $widgetDefinitions) {
    $script:WidgetTemplate.Replace('{Noun}', $definition[0]).Replace('{Type}', $definition[1]).
        Replace('{Class}', $definition[2]).Replace('{Synopsis}', $definition[3]).
        Replace('{Page}', $definition[1].Replace('::', '_'))
}
. ([scriptblock]::Create($source -join "`n"))
Remove-Variable source, definition, widgetDefinitions
