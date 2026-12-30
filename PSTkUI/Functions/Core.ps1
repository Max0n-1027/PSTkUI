# The root window, the event loop, and internal helpers used by the other functions

function New-Tk {
    <#
    .SYNOPSIS
        Creates the root window. Equivalent of Tk() in tkinter.
    .DESCRIPTION
        A script that uses PSTkUI starts by creating a window with this function,
        adds and arranges widgets, and then shows it with Start-TkMainLoop.
    .PARAMETER Title
        Text of the title bar.
    .PARAMETER Geometry
        Size and position, such as '400x300' or '400x300+100+50'.
    .PARAMETER Theme
        Theme for the ttk widgets. Run Get-TtkTheme -ListAvailable to list them.
    .PARAMETER NoDpiAwareness
        Turns off high-DPI support. Only has an effect on Windows, which then scales the window and makes text slightly blurry.
    .EXAMPLE
        $root = New-Tk -Title 'Hello' -Geometry '300x120'
        New-TtkLabel $root -Text 'Hello, world' | Set-TkPack -PadY 20
        New-TtkButton $root -Text 'Close' -Command { $root.Destroy() } | Set-TkPack
        Start-TkMainLoop $root
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(PositionalBinding = $false)]
    [OutputType([PSTkUI.TkRoot])]
    param(
        [Parameter(Position = 0)]
        [string]$Title = 'PSTkUI',
        [string]$Geometry,
        [string]$Theme,
        [switch]$NoDpiAwareness
    )
    try {
        $root = [PSTkUI.TkApp]::Create('PSTkUI', -not $NoDpiAwareness, $script:Pulse, $script:ErrorReporter)
        try {
            $root.Title($Title)
            if ($Geometry) { $root.Geometry($Geometry) }
            if ($Theme) { [void]$root.App.Call('ttk::style', 'theme', 'use', $Theme) }
        }
        catch {
            $root.Destroy()
            throw
        }
        $root
    }
    catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
}

function Start-TkMainLoop {
    <#
    .SYNOPSIS
        Shows the window and handles user input until it is closed. Equivalent of mainloop() in tkinter.
    .DESCRIPTION
        Returns when the root window is closed or $root.Quit() is called. Ctrl+C also stops it.
    .PARAMETER Root
        The window created by New-Tk. If omitted, the first window created is used.
    .EXAMPLE
        Start-TkMainLoop $root
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0, ValueFromPipeline = $true)]
        [PSTkUI.TkWidget]$Root
    )
    process { (Resolve-TkMaster $Root).MainLoop() }
}

# Falls back to the first root window when Master is omitted.
function Resolve-TkMaster([PSTkUI.TkWidget]$Master) {
    if ($Master) { return $Master }
    $app = [PSTkUI.TkApp]::Default
    if (-not $app) { throw (New-Object InvalidOperationException ([PSTkUI.Messages]::Get('NoRootWindow'))) }
    $app.Root
}

# Unwraps the .NET method invocation error so that the message from Tk is shown as is.
function ConvertTo-TkErrorRecord([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    $exception = $ErrorRecord.Exception
    while ($exception -is [System.Management.Automation.MethodInvocationException] -and $exception.InnerException) {
        $exception = $exception.InnerException
    }
    New-Object System.Management.Automation.ErrorRecord $exception, 'PSTkUI.Error', 'InvalidOperation', $null
}

# Picks the bound parameters listed in Names as Tk options.
function Select-TkOption([System.Collections.IDictionary]$Bound, [string[]]$Names) {
    $options = [ordered]@{}
    foreach ($name in $Names) {
        if (-not $Bound.ContainsKey($name)) { continue }
        # Assigning the output of an if statement would unroll arrays and break byte[], so assign the value directly.
        $options[$name] = $Bound[$name]
        if ($options[$name] -is [switch]) { $options[$name] = $options[$name].IsPresent }
    }
    $options
}

function Write-CallbackError([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    $Host.UI.WriteErrorLine([PSTkUI.Messages]::Get('CallbackFailed') + "`n" + ($ErrorRecord | Out-String).Trim())
}
