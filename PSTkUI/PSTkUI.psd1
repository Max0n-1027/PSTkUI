@{
    RootModule           = 'PSTkUI.psm1'
    ModuleVersion        = '0.2.0'
    GUID                 = 'df445d93-14cb-4d33-8436-3e18093a1305'
    Author               = 'PSTkUI contributors'
    Copyright            = '(c) 2026 PSTkUI contributors. MIT License.'
    Description          = 'Build GUIs from PowerShell in the style of Python tkinter. Tcl/Tk is included, so nothing else needs to be installed.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
    FunctionsToExport    = @(
        'New-Tk', 'Start-TkMainLoop'
        'Set-TkPack', 'Set-TkGrid', 'Set-TkPlace', 'Connect-TkScrollbar'
        'New-TkStringVar', 'New-TkIntVar', 'New-TkDoubleVar', 'New-TkBooleanVar'
        'New-TkPhotoImage', 'New-TkFont', 'Get-TkFont'
        'Set-TtkStyle', 'Get-TtkTheme', 'Set-TtkTheme'
        'Show-TkMessageBox', 'Show-TkOpenFileDialog', 'Show-TkSaveFileDialog'
        'Show-TkDirectoryDialog', 'Show-TkColorDialog', 'Show-TkInputDialog', 'Out-TkGridView'
        'New-TkButton', 'New-TkCanvas', 'New-TkCheckbutton', 'New-TkEntry', 'New-TkFrame', 'New-TkLabel'
        'New-TkLabelFrame', 'New-TkListbox', 'New-TkMenu', 'New-TkMenubutton', 'New-TkMessage', 'New-TkPanedWindow'
        'New-TkRadiobutton', 'New-TkScale', 'New-TkScrollbar', 'New-TkSpinbox', 'New-TkText', 'New-TkToplevel'
        'New-TtkButton', 'New-TtkCheckbutton', 'New-TtkCombobox', 'New-TtkEntry', 'New-TtkFrame', 'New-TtkLabel'
        'New-TtkLabelFrame', 'New-TtkMenubutton', 'New-TtkNotebook', 'New-TtkPanedWindow', 'New-TtkProgressbar'
        'New-TtkRadiobutton', 'New-TtkScale', 'New-TtkScrollbar', 'New-TtkSeparator', 'New-TtkSizegrip'
        'New-TtkSpinbox', 'New-TtkTreeview'
    )
    PrivateData          = @{
        PSData = @{
            Tags       = @('GUI', 'Tk', 'Tcl', 'tkinter', 'Out-GridView', 'Windows', 'Linux', 'MacOS', 'PSEdition_Desktop', 'PSEdition_Core')
            LicenseUri = 'https://github.com/Max0n-1027/PSTkUI/blob/master/LICENSE'
            ProjectUri = 'https://github.com/Max0n-1027/PSTkUI'
        }
    }
}
