<#
.SYNOPSIS
    Copies the bundled Tcl/Tk runtime to PSTkUI\runtime\win-x64 (for developers).
.DESCRIPTION
    Takes Tcl/Tk 8.6 (MSYS2 ucrt64 builds) from Git for Windows.
    Users of the module do not need this. Run it only to update Tcl/Tk.
    Afterwards, run tools\Update-WidgetOption.ps1 and tools\Update-Help.ps1 as well.
.EXAMPLE
    .\tools\Copy-TkRuntime.ps1
#>
[CmdletBinding()]
param(
    # Folder that contains bin\tcl86.dll and lib\tcl8.6
    [string]$Source = (Join-Path $env:ProgramFiles 'Git\ucrt64'),
    [string]$Destination = (Join-Path (Split-Path $PSScriptRoot -Parent) 'PSTkUI\runtime\win-x64')
)
$ErrorActionPreference = 'Stop'

function Copy-Tree([string]$From, [string]$To, [string[]]$Exclude = @()) {
    New-Item -ItemType Directory -Path $To -Force | Out-Null
    Get-ChildItem -LiteralPath $From | Where-Object { $Exclude -notcontains $_.Name } |
        Copy-Item -Destination $To -Recurse -Force
}

if (-not (Test-Path (Join-Path $Source 'bin\tk86.dll'))) { throw "Tcl/Tk not found: $Source" }

$bin = Join-Path $Destination 'bin'
$lib = Join-Path $Destination 'lib'
New-Item -ItemType Directory -Path $bin, $lib -Force | Out-Null

foreach ($dll in 'tcl86.dll', 'tk86.dll', 'zlib1.dll') {
    Copy-Item -LiteralPath (Join-Path $Source "bin\$dll") -Destination $bin -Force
}
# tzdata is for the Tcl clock command and demos contains Tk demos. A GUI needs neither.
Copy-Tree (Join-Path $Source 'lib\tcl8.6') (Join-Path $lib 'tcl8.6') @('tzdata')
Copy-Tree (Join-Path $Source 'lib\tk8.6') (Join-Path $lib 'tk8.6') @('demos')
# Tk only needs msgcat.
$tm = Join-Path $lib 'tcl8\8.5'
New-Item -ItemType Directory -Path $tm -Force | Out-Null
Copy-Item -Path (Join-Path $Source 'lib\tcl8\8.5\msgcat-*.tm') -Destination $tm -Force

# The licenses require including these texts when redistributing.
Copy-Item -LiteralPath (Join-Path $Source 'lib\tk8.6\demos\license.terms') -Destination (Join-Path $Destination 'LICENSE.tcltk.txt') -Force
Copy-Item -LiteralPath (Join-Path $Source 'share\licenses\zlib\LICENSE') -Destination (Join-Path $Destination 'LICENSE.zlib.txt') -Force

Get-ChildItem $bin -File | ForEach-Object {
    [pscustomobject]@{
        Name    = $_.Name
        Version = $_.VersionInfo.FileVersion
        SHA256  = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    }
}
