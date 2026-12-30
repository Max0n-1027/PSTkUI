# Images and fonts

function New-TkPhotoImage {
    <#
    .SYNOPSIS
        Loads an image. Equivalent of PhotoImage in tkinter.
    .DESCRIPTION
        Supports PNG, GIF and PPM/PGM. JPEG cannot be loaded because Tk 8.6 does not support it.
        Pass the result to -Image of a widget.
    .PARAMETER File
        Path of the image file.
    .PARAMETER Data
        Content of an image file, as byte[] or a Base64 string.
    .PARAMETER Width
        Width of an empty image in pixels.
    .PARAMETER Height
        Height of an empty image in pixels.
    .PARAMETER Master
        A widget of the window that uses the image. If omitted, the first window created is used.
    .EXAMPLE
        $logo = New-TkPhotoImage .\logo.png
        New-TkLabel $root -Image $logo | Set-TkPack
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(DefaultParameterSetName = 'File', PositionalBinding = $false)]
    [OutputType([PSTkUI.TkPhotoImage])]
    param(
        [Parameter(Mandatory = $true, Position = 0, ParameterSetName = 'File')]
        [string]$File,
        [Parameter(Mandatory = $true, ParameterSetName = 'Data')]
        [object]$Data,
        [Parameter(Mandatory = $true, ParameterSetName = 'Blank')]
        [int]$Width,
        [Parameter(Mandatory = $true, ParameterSetName = 'Blank')]
        [int]$Height,
        [PSTkUI.TkWidget]$Master
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'File', 'Data', 'Width', 'Height'
        # The current directory of Tcl differs from the PowerShell location, so pass an absolute path.
        if ($File) { $options['File'] = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($File) }
        New-Object PSTkUI.TkPhotoImage (Resolve-TkMaster $Master), $options
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function New-TkFont {
    <#
    .SYNOPSIS
        Creates a font. Equivalent of tkinter.font.Font.
    .DESCRIPTION
        Pass the font to -Font of a widget. Changing it later with Configure updates the widgets that use it.
        For one-time use, an array such as -Font @('Segoe UI', 12, 'bold') works as well.
    .PARAMETER Family
        Font family.
    .PARAMETER Size
        Size in points. A negative value is a size in pixels.
    .PARAMETER Weight
        Thickness of the characters.
    .PARAMETER Slant
        Slant of the characters.
    .PARAMETER Underline
        Underlines the text.
    .PARAMETER Overstrike
        Draws a line through the text.
    .PARAMETER Name
        Name of the font. Generated if omitted.
    .PARAMETER Master
        A widget of the window that uses the font. If omitted, the first window created is used.
    .EXAMPLE
        $title = New-TkFont -Family 'Segoe UI' -Size 18 -Weight bold
        New-TkLabel $root -Text 'Heading' -Font $title | Set-TkPack
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkFont])]
    param(
        [Parameter(Position = 0)]
        [string]$Family,
        [Parameter(Position = 1)]
        [int]$Size,
        [ValidateSet('normal', 'bold')]
        [string]$Weight,
        [ValidateSet('roman', 'italic')]
        [string]$Slant,
        [switch]$Underline,
        [switch]$Overstrike,
        [string]$Name,
        [PSTkUI.TkWidget]$Master
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Family', 'Size', 'Weight', 'Slant', 'Underline', 'Overstrike'
        New-Object PSTkUI.TkFont (Resolve-TkMaster $Master), $Name, $options
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Get-TkFont {
    <#
    .SYNOPSIS
        Gets an existing named font.
    .DESCRIPTION
        Changing TkDefaultFont changes the text of most widgets, including ttk ones.
    .PARAMETER Name
        Name of the font.
    .PARAMETER ListFamily
        Returns the names of the available font families.
    .PARAMETER Master
        A widget of the target window. If omitted, the first window created is used.
    .EXAMPLE
        (Get-TkFont TkDefaultFont).Configure(@{ family = 'Segoe UI'; size = 11 })
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(DefaultParameterSetName = 'Name', PositionalBinding = $false)]
    [OutputType([PSTkUI.TkFont], ParameterSetName = 'Name')]
    [OutputType([string], ParameterSetName = 'List')]
    param(
        [Parameter(Position = 0, ParameterSetName = 'Name')]
        [string]$Name = 'TkDefaultFont',
        [Parameter(Mandatory = $true, ParameterSetName = 'List')]
        [switch]$ListFamily,
        [PSTkUI.TkWidget]$Master
    )
    try {
        $parent = Resolve-TkMaster $Master
        if ($ListFamily) { $parent.App.CallList('font', 'families') | Sort-Object -Unique }
        else { New-Object PSTkUI.TkFont $parent, $Name, $null }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}
