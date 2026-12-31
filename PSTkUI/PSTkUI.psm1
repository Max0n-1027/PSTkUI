# PSTkUI - build GUIs from PowerShell with the bundled Tcl/Tk
Set-StrictMode -Version 2.0

# .NET types cannot be unloaded from a session, so later imports reuse the ones already loaded.
if (-not ('PSTkUI.TkApp' -as [type])) {
    Add-Type -Path (Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'src') -Filter *.cs).FullName
}

# Each culture folder (en-US, ja-JP, ...) holds one language. Adding a folder adds a language.
foreach ($folder in Get-ChildItem -LiteralPath $PSScriptRoot -Directory) {
    if (-not (Test-Path -LiteralPath (Join-Path $folder.FullName 'PSTkUI.Messages.psd1'))) { continue }
    Import-LocalizedData -BindingVariable table -BaseDirectory $PSScriptRoot -FileName 'PSTkUI.Messages.psd1' -UICulture $folder.Name
    [PSTkUI.Messages]::Register($folder.Name, $table)
}

# Find Tcl/Tk. $IsWindows does not exist in PowerShell 5.1, so ask .NET for the platform.
$script:OnWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
if ($env:PSTKUI_TCLSH) {
    # An installed Tcl/Tk 8.6, for platforms without a bundled one.
    [PSTkUI.TkApp]::Configure($PSScriptRoot, $null, $env:PSTKUI_TCLSH)
}
else {
    $platform = if ($script:OnWindows) { "win-$env:PROCESSOR_ARCHITECTURE".ToLowerInvariant().Replace('amd64', 'x64') }
    else { "$(if ($IsMacOS) { 'osx' } else { 'linux' })-$([Runtime.InteropServices.RuntimeInformation]::OSArchitecture)".ToLowerInvariant() }
    $runtime = Join-Path (Join-Path $PSScriptRoot 'runtime') $platform
    if (-not (Test-Path -LiteralPath $runtime)) {
        if ($script:OnWindows) { throw [PSTkUI.Messages]::Get('UnsupportedArchitecture', $platform) }
        throw [PSTkUI.Messages]::Get('UnsupportedPlatform', $platform)
    }
    [PSTkUI.TkApp]::Configure($PSScriptRoot, $runtime, $(if (-not $script:OnWindows) { Join-Path $runtime 'bin/tclsh8.6' }))
}

# Import-PowerShellDataFile may be missing in a 5.1 session started from PowerShell 7, so do not use it.
$script:WidgetData = & (Join-Path $PSScriptRoot 'Data\WidgetOption.ps1')

foreach ($file in 'Core', 'Widget', 'Layout', 'Variable', 'Resource', 'Style', 'Dialog', 'Grid') {
    . (Join-Path $PSScriptRoot "Functions\$file.ps1")
}

# PowerShell checks for Ctrl+C and handles its own events while running a loop. The event loop calls this regularly.
$script:Pulse = { foreach ($i in 1) { } }
$script:ErrorReporter = { param($ErrorRecord) Write-CallbackError $ErrorRecord }

$ExecutionContext.SessionState.Module.OnRemove = {
    [PSTkUI.TkApp]::DestroyAll()
    foreach ($shell in $script:GridWindow.ToArray()) { Stop-GridWindow $shell }
}

# The exported functions are listed in FunctionsToExport in PSTkUI.psd1.
