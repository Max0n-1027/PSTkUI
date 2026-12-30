<#
.SYNOPSIS
    Downloads Tcl/Tk for Linux and macOS to PSTkUI\runtime (for developers).
.DESCRIPTION
    Takes the packages of conda-forge, which run on glibc 2.17 or later and on macOS 11 or later.
    The runtime for Windows comes from tools\Copy-TkRuntime.ps1.
    Users of the module do not need this. Run it only to update Tcl/Tk.
    Requires a tar command that supports Zstandard, such as the one in Windows 11.
.EXAMPLE
    .\tools\Get-TkRuntime.ps1
#>
[CmdletBinding()]
param(
    # Packages that already exist in this folder are not downloaded again.
    [string]$DownloadDirectory = (Join-Path ([IO.Path]::GetTempPath()) 'pstkui-runtime'),
    [string]$Destination = (Join-Path (Split-Path $PSScriptRoot -Parent) 'PSTkUI/runtime')
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$packages = @{
    'linux-x64'   = [ordered]@{
        'linux-64/tk-8.6.13-xft_h590fa25_4'      = '7d73fefb96af03a88dc3ed5d723f416cfe0201724504e2d40160834c97ea4ff5'
        'linux-64/libzlib-1.3.2-hc0fcb76_4'      = '0b0ff174da9faea7d76cbb844cc6bc566a1bb2ab7a03d1d4d2959ea984d247c3'
        'linux-64/xorg-libxft-2.3.9-hc4b6b35_1'  = '593cfc291edb5665f0088f9a48f02ed2a25b4e2f836dcb7b13c00f20d33ff581'
    }
    'linux-arm64' = [ordered]@{
        'linux-aarch64/tk-8.6.13-xft_h9ebab88_4'     = 'fb53b590ae472e28c53a61e920690e8cb80ce9eb73a4356f67d1ce0bfb0a99be'
        'linux-aarch64/libzlib-1.3.2-hef77f89_4'     = 'faeb5886b73b781af423464b431bdcf30aa2c59cda04f9861a7c404b5d1769bf'
        'linux-aarch64/xorg-libxft-2.3.9-hf5ff893_1' = '52cf4290636c6c621068f319ec4ae8d76e4264c46b924112008cb488c6d98513'
    }
    'osx-x64'     = [ordered]@{
        'osx-64/tk-8.6.13-ha6c374e_4'      = '74e5fabcaf6ca0db052c645646ea04ded98a5eb7540483217f8101a819eb3107'
        'osx-64/libzlib-1.3.2-ha1762fc_4'  = '6251fd09aed83011533d5ad3aa5ea3734a4f6bf930284129bc95c7963cb45e05'
    }
    'osx-arm64'   = [ordered]@{
        'osx-arm64/tk-8.6.13-hbeba79b_4'     = '857d89087ae7f2c328cf256728affcb7343031a148b4af847334d248a9cf564c'
        'osx-arm64/libzlib-1.3.2-hd9a3630_4' = '0e4f1c06ab6a229b88e87ae0bb0359303cd6ee0d61e26bdeb93fd63e4c321d6e'
    }
}
# Files to include if they exist: path in the package and path in the runtime.
$binaries = @(
    @('bin/tclsh8.6', 'bin/tclsh8.6'),
    @('lib/libtcl8.6.so', 'lib/libtcl8.6.so'), @('lib/libtcl8.6.dylib', 'lib/libtcl8.6.dylib'),
    @('lib/libtk8.6.so', 'lib/libtk8.6.so'), @('lib/libtk8.6.dylib', 'lib/libtk8.6.dylib'),
    # Installed under the name that the other libraries refer to, because modules cannot contain symbolic links.
    @('lib/libz.so.1.3.2', 'lib/libz.so.1'), @('lib/libz.1.3.2.dylib', 'lib/libz.1.dylib'),
    @('lib/libXft.so.2.3.9', 'lib/libXft.so.2'),
    @('info/licenses/tcl8.6.13/license.terms', 'LICENSE.tcltk.txt'),
    @('info/licenses/LICENSE', 'LICENSE.zlib.txt'),
    @('info/licenses/COPYING', 'LICENSE.libxft.txt')
)

# tar of Git for Windows, which may come first in PATH, does not support this format.
$tar = if ($env:SystemRoot) { Join-Path $env:SystemRoot 'System32\tar.exe' } else { 'tar' }
function Expand-Package([string]$Path, [string]$Folder) {
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null
    & $tar -xf $Path -C $Folder
    foreach ($archive in Get-ChildItem -LiteralPath $Folder -Filter *.tar.zst) {
        # Symbolic links are not needed, and creating them fails without special permissions on Windows.
        & $tar -xf $archive.FullName -C $Folder 2>$null
    }
}

function Copy-Tree([string]$From, [string]$To, [string[]]$Exclude = @()) {
    New-Item -ItemType Directory -Path $To -Force | Out-Null
    Get-ChildItem -LiteralPath $From | Where-Object { $Exclude -notcontains $_.Name } | Copy-Item -Destination $To -Recurse -Force
}

foreach ($platform in $packages.Keys) {
    $target = Join-Path $Destination $platform
    New-Item -ItemType Directory -Path (Join-Path $target 'bin'), (Join-Path $target 'lib') -Force | Out-Null
    foreach ($package in $packages[$platform].Keys) {
        $file = Join-Path $DownloadDirectory "$package.conda"
        New-Item -ItemType Directory -Path (Split-Path $file -Parent) -Force | Out-Null
        if (-not (Test-Path -LiteralPath $file)) {
            Invoke-WebRequest -Uri "https://conda.anaconda.org/conda-forge/$package.conda" -OutFile $file -UseBasicParsing
        }
        if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ne $packages[$platform][$package]) { throw "Unexpected content: $file" }

        $folder = Join-Path $DownloadDirectory "expanded/$package"
        Expand-Package $file $folder
        foreach ($entry in $binaries) {
            $source = Join-Path $folder $entry[0]
            if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination (Join-Path $target $entry[1]) -Force }
        }
        if ($package -like '*/tk-*') {
            Copy-Tree (Join-Path $folder 'lib/tcl8.6') (Join-Path $target 'lib/tcl8.6') @('tzdata', 'tclAppInit.c')
            Copy-Tree (Join-Path $folder 'lib/tk8.6') (Join-Path $target 'lib/tk8.6') @('demos', 'tkAppInit.c')
            $modules = Join-Path $target 'lib/tcl8/8.5'
            New-Item -ItemType Directory -Path $modules -Force | Out-Null
            Copy-Item -Path (Join-Path $folder 'lib/tcl8/8.5/msgcat-*.tm') -Destination $modules -Force
        }
    }
    foreach ($name in 'bin/tclsh8.6', 'lib/tcl8.6/init.tcl', 'lib/tk8.6/tk.tcl', 'LICENSE.tcltk.txt', 'LICENSE.zlib.txt') {
        if (-not (Test-Path -LiteralPath (Join-Path $target $name))) { throw "Missing: $platform/$name" }
    }
    "Updated: $target"
}
