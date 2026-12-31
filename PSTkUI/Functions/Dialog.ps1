# Standard dialogs. They also work on their own, without calling New-Tk first.

# Runs Action with a parent window. If there is no window, a hidden one is created temporarily.
function Invoke-WithDialogParent([PSTkUI.TkWidget]$Parent, [scriptblock]$Action) {
    if ($Parent) { return & $Action $Parent }
    $app = [PSTkUI.TkApp]::Default
    if ($app) { return & $Action $app.Root }
    $root = New-Tk
    try {
        $root.Withdraw()
        & $Action $root
    }
    finally { $root.Destroy() }
}

# Shows a window that is ready but still hidden, and waits until it is closed. Focus is the widget that receives the keys.
function Wait-DialogWindow([PSTkUI.TkWindow]$Window, [PSTkUI.TkWidget]$Owner, [PSTkUI.TkWidget]$Focus) {
    $ownerWindow = $Owner.WinfoToplevel()
    # A window that is transient for a hidden parent would be hidden as well.
    if ($ownerWindow.WinfoViewable()) {
        $Window.Transient($ownerWindow)
        # If the parent has only just appeared, Tk creates the window again on Windows, and sometimes leaves it hidden.
        # Nothing would respond anymore because of the grab.
        if ($script:OnWindows) {
            $Window.Bind('<Unmap>', {
                    if ($Window.State() -eq 'withdrawn' -and $ownerWindow.WinfoViewable()) {
                        $Window.Deiconify()
                        $Focus.FocusForce()
                    }
                })
        }
    }
    $Window.Center()
    $Window.Lift()
    $Window.GrabSet()
    $Focus.FocusForce()
    $Owner.WaitWindow($Window)
}

# Turns a dictionary of options into an array of Tcl arguments.
function ConvertTo-TkArgument([string]$Command, [System.Collections.IDictionary]$Options) {
    $words = @($Command)
    foreach ($entry in $Options.GetEnumerator()) {
        $words += '-' + "$($entry.Key)".ToLowerInvariant()
        $words += , $entry.Value
    }
    , [object[]]$words
}

# Turns @{ 'Text' = '*.txt' } into the {{Text} {.txt}} format of Tk.
function ConvertTo-TkFileType([System.Collections.IDictionary]$FileType) {
    $list = @()
    foreach ($entry in $FileType.GetEnumerator()) {
        $extensions = @(foreach ($pattern in @($entry.Value)) {
                if ('*', '*.*' -contains $pattern) { '*' } else { '.' + "$pattern".TrimStart('*').TrimStart('.') }
            })
        $list += , @("$($entry.Key)", $extensions)
    }
    , $list
}

# Tk always returns paths with slashes.
function ConvertFrom-TkPath([string]$Path) {
    if ($Path) { $Path.Replace('/', [string][IO.Path]::DirectorySeparatorChar) }
}

function Show-TkMessageBox {
    <#
    .SYNOPSIS
        Shows a message box. Equivalent of tkinter.messagebox.
    .DESCRIPTION
        Returns the name of the pressed button: 'ok', 'cancel', 'yes', 'no', 'retry', 'abort' or 'ignore'.
        Returns nothing if there is only an OK button, which is the default for -Type.
        On Windows and macOS, the operating system chooses the language of the buttons.
        On Linux, it follows the display language of PowerShell.
    .PARAMETER Message
        The message.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER Detail
        Additional text shown below the message.
    .PARAMETER Type
        The combination of buttons.
    .PARAMETER Icon
        The icon.
    .PARAMETER Default
        The button that is selected initially.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        Show-TkMessageBox 'Saved.'
    .EXAMPLE
        if ((Show-TkMessageBox 'Delete this item?' -Type yesno -Icon warning) -eq 'yes') { 'Deleting' }
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [AllowEmptyString()]
        [string]$Message,
        [Parameter(Position = 1)]
        [string]$Title,
        [string]$Detail,
        [ValidateSet('ok', 'okcancel', 'yesno', 'yesnocancel', 'retrycancel', 'abortretryignore')]
        [string]$Type = 'ok',
        [ValidateSet('info', 'warning', 'error', 'question')]
        [string]$Icon = 'info',
        [ValidateSet('ok', 'cancel', 'yes', 'no', 'retry', 'abort', 'ignore')]
        [string]$Default,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Message', 'Title', 'Detail', 'Default'
        $options['Type'] = $Type
        $options['Icon'] = $Icon
        $answer = Invoke-WithDialogParent $Parent {
            param($Owner)
            $options['Parent'] = $Owner
            $Owner.App.Call((ConvertTo-TkArgument 'tk_messageBox' $options))
        }
        if ($Type -ne 'ok') { $answer }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Show-TkOpenFileDialog {
    <#
    .SYNOPSIS
        Lets the user choose a file and returns its path. Equivalent of askopenfilename in tkinter.filedialog.
    .DESCRIPTION
        Returns nothing if the dialog is cancelled.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER InitialDirectory
        The folder shown first.
    .PARAMETER InitialFile
        The file name entered initially.
    .PARAMETER FileType
        The file types to choose from. Use [ordered] to keep their order.
    .PARAMETER Multiple
        Allows choosing more than one file.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        $path = Show-TkOpenFileDialog -FileType ([ordered]@{ 'Images' = '*.png', '*.gif'; 'All files' = '*.*' })
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string]$Title,
        [string]$InitialDirectory,
        [string]$InitialFile,
        [System.Collections.IDictionary]$FileType,
        [switch]$Multiple,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Title', 'InitialFile', 'Multiple'
        if ($InitialDirectory) { $options['InitialDir'] = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($InitialDirectory) }
        if ($FileType) { $options['FileTypes'] = ConvertTo-TkFileType $FileType }
        Invoke-WithDialogParent $Parent {
            param($Owner)
            $options['Parent'] = $Owner
            $words = ConvertTo-TkArgument 'tk_getOpenFile' $options
            if ($Multiple) { $Owner.App.CallList($words) | ForEach-Object { ConvertFrom-TkPath $_ } }
            else { ConvertFrom-TkPath $Owner.App.Call($words) }
        }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Show-TkSaveFileDialog {
    <#
    .SYNOPSIS
        Lets the user choose where to save and returns the path. Equivalent of asksaveasfilename in tkinter.filedialog.
    .DESCRIPTION
        Returns nothing if the dialog is cancelled.
        Choosing an existing file asks for confirmation before overwriting it.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER InitialDirectory
        The folder shown first.
    .PARAMETER InitialFile
        The file name entered initially.
    .PARAMETER FileType
        The file types to choose from. Use [ordered] to keep their order.
    .PARAMETER DefaultExtension
        The extension added when none is entered, such as '.txt'.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        $path = Show-TkSaveFileDialog -DefaultExtension '.txt' -FileType @{ 'Text' = '*.txt' }
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string]$Title,
        [string]$InitialDirectory,
        [string]$InitialFile,
        [System.Collections.IDictionary]$FileType,
        [string]$DefaultExtension,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Title', 'InitialFile', 'DefaultExtension'
        if ($InitialDirectory) { $options['InitialDir'] = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($InitialDirectory) }
        if ($FileType) { $options['FileTypes'] = ConvertTo-TkFileType $FileType }
        Invoke-WithDialogParent $Parent {
            param($Owner)
            $options['Parent'] = $Owner
            ConvertFrom-TkPath $Owner.App.Call((ConvertTo-TkArgument 'tk_getSaveFile' $options))
        }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Show-TkDirectoryDialog {
    <#
    .SYNOPSIS
        Lets the user choose a folder and returns its path. Equivalent of askdirectory in tkinter.filedialog.
    .DESCRIPTION
        Returns nothing if the dialog is cancelled.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER InitialDirectory
        The folder shown first.
    .PARAMETER MustExist
        Only allows choosing an existing folder.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        $folder = Show-TkDirectoryDialog -MustExist
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string]$Title,
        [string]$InitialDirectory,
        [switch]$MustExist,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Title', 'MustExist'
        if ($InitialDirectory) { $options['InitialDir'] = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($InitialDirectory) }
        Invoke-WithDialogParent $Parent {
            param($Owner)
            $options['Parent'] = $Owner
            ConvertFrom-TkPath $Owner.App.Call((ConvertTo-TkArgument 'tk_chooseDirectory' $options))
        }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Show-TkColorDialog {
    <#
    .SYNOPSIS
        Lets the user choose a color and returns it as '#rrggbb'. Equivalent of askcolor in tkinter.colorchooser.
    .DESCRIPTION
        Returns nothing if the dialog is cancelled.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER InitialColor
        The color selected initially.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        $color = Show-TkColorDialog -InitialColor '#1f6feb'
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string]$Title,
        [string]$InitialColor,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        $options = Select-TkOption $PSBoundParameters 'Title', 'InitialColor'
        $color = Invoke-WithDialogParent $Parent {
            param($Owner)
            $options['Parent'] = $Owner
            $Owner.App.Call((ConvertTo-TkArgument 'tk_chooseColor' $options))
        }
        if ($color) { $color }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Show-TkInputDialog {
    <#
    .SYNOPSIS
        Asks for one line of text. Equivalent of askstring in tkinter.simpledialog.
    .DESCRIPTION
        Returns the text, or nothing if the dialog is cancelled.
        The buttons and the default title follow the display language of PowerShell.
    .PARAMETER Prompt
        The text shown above the input field.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER Default
        The text entered initially.
    .PARAMETER Mask
        Hides the characters while typing.
    .PARAMETER Parent
        The parent window. If omitted, the first window created is used.
    .EXAMPLE
        $name = Show-TkInputDialog 'Enter your name'
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Prompt,
        [Parameter(Position = 1)]
        [string]$Title = [PSTkUI.Messages]::Get('InputDialogTitle'),
        [string]$Default = '',
        [switch]$Mask,
        [PSTkUI.TkWidget]$Parent
    )
    try {
        Invoke-WithDialogParent $Parent {
            param($Owner)
            # Callbacks run in a different scope, so receive the result through a reference type.
            $state = @{ Value = $null }
            $window = New-TkToplevel $Owner
            $window.Withdraw()
            $window.Title($Title)
            $window.Resizable($false, $false)

            $body = New-TtkFrame $window -Padding 12 | Set-TkPack -Fill both -Expand -PassThru
            New-TtkLabel $body -Text $Prompt | Set-TkGrid 0 0 -ColumnSpan 2 -Sticky w
            $entry = New-TtkEntry $body -Width 40 | Set-TkGrid 1 0 -ColumnSpan 2 -Sticky ew -PadY @(6, 12) -PassThru
            if ($Mask) { $entry.Configure(@{ show = [string][char]0x25CF }) }
            $entry.Insert(0, $Default)
            $entry.SelectAll()

            $accept = { $state.Value = $entry.Get(); $window.Destroy() }
            $cancel = { $window.Destroy() }
            New-TtkButton $body -Text ([PSTkUI.Messages]::Get('ButtonOK')) -Command $accept -Default active |
                Set-TkGrid 2 0 -Sticky e -PadX @(0, 6)
            New-TtkButton $body -Text ([PSTkUI.Messages]::Get('ButtonCancel')) -Command $cancel | Set-TkGrid 2 1 -Sticky e
            $body.GridColumnConfigure(0, @{ weight = 1 })
            $window.Bind('<Return>', $accept)
            $window.Bind('<Escape>', $cancel)

            Wait-DialogWindow $window $Owner $entry
            if ($null -ne $state.Value) { $state.Value }
        }
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}
