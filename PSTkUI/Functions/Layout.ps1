# Widget layout. These do the same as methods like $widget.Pack(@{ ... }), but work in a pipeline.

function Set-TkPack {
    <#
    .SYNOPSIS
        Places widgets one after another along a side of the parent. Equivalent of pack() in tkinter.
    .DESCRIPTION
        Widgets are packed in the order of the calls, each taking space from what is left of the parent.
    .PARAMETER Widget
        The widget to place.
    .PARAMETER Side
        The side of the parent to pack against. The default is top.
    .PARAMETER Fill
        The direction in which the widget stretches to fill its space.
    .PARAMETER Expand
        Assigns leftover space to the widget. Combine it with -Fill to stretch the widget itself.
    .PARAMETER Anchor
        Where to put the widget when its space is larger than the widget.
    .PARAMETER PadX
        Outer margin on the left and right in pixels. Use @(left, right) to set them separately.
    .PARAMETER PadY
        Outer margin on the top and bottom in pixels. Use @(top, bottom) to set them separately.
    .PARAMETER IPadX
        Inner margin on the left and right in pixels.
    .PARAMETER IPadY
        Inner margin on the top and bottom in pixels.
    .PARAMETER Before
        Packs the widget before this one.
    .PARAMETER After
        Packs the widget after this one.
    .PARAMETER In
        The container to place the widget in. The default is its parent.
    .PARAMETER PassThru
        Returns the widget. Use it to store the widget in a variable.
    .EXAMPLE
        $name = New-TtkEntry $root | Set-TkPack -Fill x -PadX 10 -PassThru
    .LINK
        https://www.tcl-lang.org/man/tcl8.6/TkCmd/pack.htm
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [PSTkUI.TkWidget]$Widget,
        [ValidateSet('top', 'bottom', 'left', 'right')]
        [string]$Side,
        [ValidateSet('none', 'x', 'y', 'both')]
        [string]$Fill,
        [switch]$Expand,
        [ValidateSet('n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw', 'center')]
        [string]$Anchor,
        [object]$PadX,
        [object]$PadY,
        [object]$IPadX,
        [object]$IPadY,
        [PSTkUI.TkWidget]$Before,
        [PSTkUI.TkWidget]$After,
        [PSTkUI.TkWidget]$In,
        [switch]$PassThru
    )
    process {
        try {
            $Widget.Pack((Select-TkOption $PSBoundParameters 'Side', 'Fill', 'Expand', 'Anchor', 'PadX', 'PadY', 'IPadX', 'IPadY', 'Before', 'After', 'In'))
        }
        catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
        if ($PassThru) { $Widget }
    }
}

function Set-TkGrid {
    <#
    .SYNOPSIS
        Places widgets in the cells of a table. Equivalent of grid() in tkinter.
    .DESCRIPTION
        To let rows or columns grow with the window, set weight with GridRowConfigure or GridColumnConfigure of the parent.
    .PARAMETER Widget
        The widget to place.
    .PARAMETER Row
        Row number, starting at 0.
    .PARAMETER Column
        Column number, starting at 0.
    .PARAMETER RowSpan
        Number of rows the widget occupies.
    .PARAMETER ColumnSpan
        Number of columns the widget occupies.
    .PARAMETER Sticky
        The edges of the cell to stick to. 'ew' stretches horizontally, and 'nsew' fills the whole cell.
    .PARAMETER PadX
        Outer margin on the left and right in pixels. Use @(left, right) to set them separately.
    .PARAMETER PadY
        Outer margin on the top and bottom in pixels. Use @(top, bottom) to set them separately.
    .PARAMETER IPadX
        Inner margin on the left and right in pixels.
    .PARAMETER IPadY
        Inner margin on the top and bottom in pixels.
    .PARAMETER In
        The container to place the widget in. The default is its parent.
    .PARAMETER PassThru
        Returns the widget. Use it to store the widget in a variable.
    .EXAMPLE
        New-TtkLabel $root -Text 'Name' | Set-TkGrid 0 0 -Sticky w
        $name = New-TtkEntry $root | Set-TkGrid 0 1 -Sticky ew -PassThru
        $root.GridColumnConfigure(1, @{ weight = 1 })
    .LINK
        https://www.tcl-lang.org/man/tcl8.6/TkCmd/grid.htm
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [PSTkUI.TkWidget]$Widget,
        [Parameter(Position = 0)]
        [int]$Row,
        [Parameter(Position = 1)]
        [int]$Column,
        [int]$RowSpan,
        [int]$ColumnSpan,
        [string]$Sticky,
        [object]$PadX,
        [object]$PadY,
        [object]$IPadX,
        [object]$IPadY,
        [PSTkUI.TkWidget]$In,
        [switch]$PassThru
    )
    process {
        try {
            $Widget.Grid((Select-TkOption $PSBoundParameters 'Row', 'Column', 'RowSpan', 'ColumnSpan', 'Sticky', 'PadX', 'PadY', 'IPadX', 'IPadY', 'In'))
        }
        catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
        if ($PassThru) { $Widget }
    }
}

function Set-TkPlace {
    <#
    .SYNOPSIS
        Places widgets at coordinates. Equivalent of place() in tkinter.
    .DESCRIPTION
        Positions and sizes can be given in pixels, relative to the parent, or as a combination of both.
    .PARAMETER Widget
        The widget to place.
    .PARAMETER X
        Horizontal position in pixels.
    .PARAMETER Y
        Vertical position in pixels.
    .PARAMETER RelX
        Horizontal position relative to the width of the parent (0 to 1).
    .PARAMETER RelY
        Vertical position relative to the height of the parent (0 to 1).
    .PARAMETER Width
        Width in pixels.
    .PARAMETER Height
        Height in pixels.
    .PARAMETER RelWidth
        Width relative to the width of the parent (0 to 1).
    .PARAMETER RelHeight
        Height relative to the height of the parent (0 to 1).
    .PARAMETER Anchor
        The point of the widget that is placed at the position. The default is nw (top left).
    .PARAMETER In
        The container to place the widget in. The default is its parent.
    .PARAMETER PassThru
        Returns the widget. Use it to store the widget in a variable.
    .EXAMPLE
        New-TtkButton $root -Text 'Center' | Set-TkPlace -RelX 0.5 -RelY 0.5 -Anchor center
    .LINK
        https://www.tcl-lang.org/man/tcl8.6/TkCmd/place.htm
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [PSTkUI.TkWidget]$Widget,
        [object]$X,
        [object]$Y,
        [double]$RelX,
        [double]$RelY,
        [object]$Width,
        [object]$Height,
        [double]$RelWidth,
        [double]$RelHeight,
        [ValidateSet('n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw', 'center')]
        [string]$Anchor,
        [PSTkUI.TkWidget]$In,
        [switch]$PassThru
    )
    process {
        try {
            $Widget.Place((Select-TkOption $PSBoundParameters 'X', 'Y', 'RelX', 'RelY', 'Width', 'Height', 'RelWidth', 'RelHeight', 'Anchor', 'In'))
        }
        catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
        if ($PassThru) { $Widget }
    }
}

function Connect-TkScrollbar {
    <#
    .SYNOPSIS
        Connects a scrollbar to a widget such as Text, Listbox, Treeview or Canvas.
    .DESCRIPTION
        The direction is taken from -Orient of the scrollbar.
    .PARAMETER Scrollbar
        The scrollbar.
    .PARAMETER Widget
        The widget to scroll.
    .EXAMPLE
        $text = New-TkText $root | Set-TkPack -Side left -Fill both -Expand -PassThru
        $bar = New-TtkScrollbar $root | Set-TkPack -Side right -Fill y -PassThru
        Connect-TkScrollbar $bar $text
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [PSTkUI.TkScrollbar]$Scrollbar,
        [Parameter(Mandatory = $true, Position = 1)]
        [PSTkUI.TkWidget]$Widget
    )
    try {
        $axis = if ($Scrollbar.Cget('orient') -eq 'horizontal') { 'x' } else { 'y' }
        $Widget.Configure(@{ "${axis}scrollcommand" = $Scrollbar.Command('set') })
        $Scrollbar.Configure(@{ command = $Widget.Command("${axis}view") })
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}
