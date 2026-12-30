# Variables linked to widgets

function New-TkVariableCore([string]$Type, [System.Collections.IDictionary]$Bound) {
    New-Object PSTkUI.TkVariable (Resolve-TkMaster $Bound['Master']), $Type, $Bound['Value']
}

function New-TkStringVar {
    <#
    .SYNOPSIS
        Creates a string variable. Equivalent of StringVar in tkinter.
    .DESCRIPTION
        Pass it to -TextVariable or -Variable of a widget to keep the variable and the screen in sync.
        Read and write the value through $var.Value. The last value stays readable after the window is closed.
    .PARAMETER Value
        Initial value.
    .PARAMETER Master
        A widget of the window that owns the variable. If omitted, the first window created is used.
    .EXAMPLE
        $name = New-TkStringVar 'initial value'
        New-TtkEntry $root -TextVariable $name | Set-TkPack
        $name.Value = 'new value'
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkVariable])]
    param(
        [Parameter(Position = 0)]
        [AllowNull()]
        [object]$Value,
        [PSTkUI.TkWidget]$Master
    )
    try { New-TkVariableCore 'String' $PSBoundParameters }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function New-TkIntVar {
    <#
    .SYNOPSIS
        Creates an integer variable. Equivalent of IntVar in tkinter.
    .DESCRIPTION
        Works like New-TkStringVar, but the value is an integer.
    .PARAMETER Value
        Initial value.
    .PARAMETER Master
        A widget of the window that owns the variable. If omitted, the first window created is used.
    .EXAMPLE
        $count = New-TkIntVar 0
        $count.Value++
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkVariable])]
    param(
        [Parameter(Position = 0)]
        [long]$Value,
        [PSTkUI.TkWidget]$Master
    )
    try { New-TkVariableCore 'Int' $PSBoundParameters }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function New-TkDoubleVar {
    <#
    .SYNOPSIS
        Creates a floating-point variable. Equivalent of DoubleVar in tkinter.
    .DESCRIPTION
        Works like New-TkStringVar, but the value is a floating-point number.
    .PARAMETER Value
        Initial value.
    .PARAMETER Master
        A widget of the window that owns the variable. If omitted, the first window created is used.
    .EXAMPLE
        $volume = New-TkDoubleVar 0.5
        New-TtkScale $root -From 0 -To 1 -Variable $volume | Set-TkPack
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkVariable])]
    param(
        [Parameter(Position = 0)]
        [double]$Value,
        [PSTkUI.TkWidget]$Master
    )
    try { New-TkVariableCore 'Double' $PSBoundParameters }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function New-TkBooleanVar {
    <#
    .SYNOPSIS
        Creates a Boolean variable. Equivalent of BooleanVar in tkinter.
    .DESCRIPTION
        Works like New-TkStringVar, but the value is $true or $false.
    .PARAMETER Value
        Initial value.
    .PARAMETER Master
        A widget of the window that owns the variable. If omitted, the first window created is used.
    .EXAMPLE
        $enabled = New-TkBooleanVar $true
        New-TtkCheckbutton $root -Text 'Enabled' -Variable $enabled | Set-TkPack
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkVariable])]
    param(
        [Parameter(Position = 0)]
        [bool]$Value,
        [PSTkUI.TkWidget]$Master
    )
    try { New-TkVariableCore 'Boolean' $PSBoundParameters }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}
