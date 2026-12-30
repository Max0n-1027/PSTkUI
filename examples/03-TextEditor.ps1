# Text editor: menus, shortcuts, scrollbars and file dialogs
param([string]$Path)
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI')

$root = New-Tk -Title 'PSTkUI Editor' -Geometry '900x600'
$state = @{ Path = $null }
$status = New-TkStringVar
$fileTypes = [ordered]@{ 'Text' = '*.txt', '*.md', '*.log'; 'PowerShell' = '*.ps1', '*.psm1'; 'All files' = '*.*' }

# Place the status bar at the bottom first, and use the rest for the text.
New-TtkLabel $root -TextVariable $status -Padding @(8, 3) | Set-TkPack -Side bottom -Fill x
$body = New-TtkFrame $root | Set-TkPack -Fill both -Expand -PassThru
$body.GridRowConfigure(0, @{ weight = 1 })
$body.GridColumnConfigure(0, @{ weight = 1 })
$text = New-TkText $body -Undo $true -Wrap none -Font @('Consolas', 12) -Relief flat -PadX 8 -PadY 8 |
    Set-TkGrid 0 0 -Sticky nsew -PassThru
$vertical = New-TtkScrollbar $body -Orient vertical | Set-TkGrid 0 1 -Sticky ns -PassThru
$horizontal = New-TtkScrollbar $body -Orient horizontal | Set-TkGrid 1 0 -Sticky ew -PassThru
Connect-TkScrollbar $vertical $text
Connect-TkScrollbar $horizontal $text

function Update-Title {
    $file = if ($state.Path) { Split-Path $state.Path -Leaf } else { 'Untitled' }
    $mark = if ($text.EditModified()) { '*' } else { '' }
    $root.Title("$mark$file - PSTkUI Editor")
}

function Update-Status {
    $line, $column = $text.Index('insert').Split('.')
    $status.Value = "Line $line, column $([int]$column + 1)    $($text.Get().Length) characters"
}

function Reset-Editor([string]$Content, [string]$NewPath) {
    $text.Set($Content)
    $text.EditReset()
    $text.EditModified($false)
    $text.MarkSet('insert', '1.0')
    $state.Path = $NewPath
    Update-Title
    Update-Status
}

# Returns $true if it is fine to continue.
function Confirm-Discard {
    if (-not $text.EditModified()) { return $true }
    switch (Show-TkMessageBox 'Save the changes?' 'PSTkUI Editor' -Type yesnocancel -Icon warning) {
        'yes' { Save-Document }
        'no' { $true }
        default { $false }
    }
}

function Open-Document {
    if (-not (Confirm-Discard)) { return }
    $file = Show-TkOpenFileDialog -FileType $fileTypes
    if ($file) { Reset-Editor ([IO.File]::ReadAllText($file)) $file }
}

# Returns $true if the document was saved.
function Save-Document([switch]$As) {
    $file = $state.Path
    if ($As -or -not $file) { $file = Show-TkSaveFileDialog -DefaultExtension '.txt' -FileType $fileTypes }
    if (-not $file) { return $false }
    [IO.File]::WriteAllText($file, $text.Get().Replace("`n", "`r`n"), (New-Object Text.UTF8Encoding($true)))
    $state.Path = $file
    $text.EditModified($false)
    Update-Title
    $true
}

$menu = New-TkMenu $root
$root.Configure(@{ menu = $menu })

$fileMenu = New-TkMenu $menu
$menu.AddCascade(@{ label = 'File'; underline = 0; menu = $fileMenu })
$new = { if (Confirm-Discard) { Reset-Editor '' '' } }
$open = { Open-Document }
$save = { $null = Save-Document }
$close = { if (Confirm-Discard) { $root.Destroy() } }
$fileMenu.AddCommand(@{ label = 'New'; accelerator = 'Ctrl+N'; command = $new })
$fileMenu.AddCommand(@{ label = 'Open...'; accelerator = 'Ctrl+O'; command = $open })
$fileMenu.AddCommand(@{ label = 'Save'; accelerator = 'Ctrl+S'; command = $save })
$fileMenu.AddCommand(@{ label = 'Save As...'; command = { $null = Save-Document -As } })
$fileMenu.AddSeparator()
$fileMenu.AddCommand(@{ label = 'Exit'; command = $close })

$editMenu = New-TkMenu $menu
$menu.AddCascade(@{ label = 'Edit'; underline = 0; menu = $editMenu })
foreach ($item in @('Undo', 'Ctrl+Z', '<<Undo>>'), @('Redo', 'Ctrl+Y', '<<Redo>>'), $null,
    @('Cut', 'Ctrl+X', '<<Cut>>'), @('Copy', 'Ctrl+C', '<<Copy>>'), @('Paste', 'Ctrl+V', '<<Paste>>')) {
    if (-not $item) { $editMenu.AddSeparator(); continue }
    # Capture the current value of the loop variable in each script block.
    $virtualEvent = $item[2]
    $editMenu.AddCommand(@{ label = $item[0]; accelerator = $item[1]; command = { $text.EventGenerate($virtualEvent) }.GetNewClosure() })
}

$root.Bind('<Control-n>', $new)
$root.Bind('<Control-s>', $save)
# Ctrl+O inserts a line break in Text by default. Return 'break' to prevent that.
$text.Bind('<Control-o>', { Open-Document; 'break' })
$text.Bind('<<Modified>>', { Update-Title })
$text.Bind('<KeyRelease>', { Update-Status })
$text.Bind('<ButtonRelease-1>', { Update-Status })
$root.Protocol('WM_DELETE_WINDOW', $close)

if ($Path) { Reset-Editor ([IO.File]::ReadAllText((Resolve-Path $Path).ProviderPath)) (Resolve-Path $Path).ProviderPath }
else { Reset-Editor '' '' }
$text.Focus()
Start-TkMainLoop $root
