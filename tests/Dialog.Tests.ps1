# Dialogs, process exit and file formats
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

if ($onWindows -and -not ('PstkUITest.Win32' -as [type])) {
    Add-Type -Namespace PstkUITest -Name Win32 -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string className, string title);
[DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr window, uint message, IntPtr wParam, IntPtr lParam);
'@
}

# Native dialogs block the caller, so press their buttons from another thread.
# Titles must contain the process ID to keep parallel test runs apart.
function Start-DialogResponse([string]$Title, [int]$ButtonId, [string]$ButtonText) {
    if (-not $onWindows) { Start-TkDialogResponse $Title $ButtonText; return }
    $shell = [powershell]::Create().AddScript({
            param($Title, $ButtonId)
            # A dialog may ignore buttons right after it appears, so repeat until it closes.
            $found = $false
            foreach ($i in 1..100) {
                Start-Sleep -Milliseconds 150
                $window = [PstkUITest.Win32]::FindWindowW('#32770', $Title)
                if ($window -ne [IntPtr]::Zero) {
                    $found = $true
                    $null = [PstkUITest.Win32]::PostMessageW($window, 0x111, [IntPtr]$ButtonId, [IntPtr]::Zero)
                }
                elseif ($found) { return }
            }
        }).AddArgument($Title).AddArgument($ButtonId)
    $null = $shell.BeginInvoke()
}

Test-Case 'Message boxes work with and without a window' {
    Start-DialogResponse "PSTkUI テスト 1 $PID" 6 'Yes'
    Assert-Equal (Show-TkMessageBox '続けますか?' "PSTkUI テスト 1 $PID" -Type yesno) 'yes'
    Assert-True ($null -eq [PSTkUI.TkApp]::Default) 'the temporary window still exists'
    $root = New-Tk
    Start-DialogResponse "PSTkUI テスト 2 $PID" 2 'OK'
    Assert-Equal @(Show-TkMessageBox '保存しました' "PSTkUI テスト 2 $PID" -Detail '補足').Count 0
    Assert-True $root.WinfoExists()
}

Test-Case 'File and color dialogs return nothing when cancelled' {
    $root = New-Tk
    Start-DialogResponse "PSTkUI 開く $PID" 2 'Cancel'
    Assert-Equal @(Show-TkOpenFileDialog -Title "PSTkUI 開く $PID" -InitialDirectory $env:SystemRoot -FileType ([ordered]@{ '画像' = '*.png', '*.gif'; 'すべて' = '*.*' })).Count 0
    Start-DialogResponse "PSTkUI 複数 $PID" 2 'Cancel'
    Assert-Equal @(Show-TkOpenFileDialog -Title "PSTkUI 複数 $PID" -Multiple).Count 0
    Start-DialogResponse "PSTkUI 保存 $PID" 2 'Cancel'
    Assert-Equal @(Show-TkSaveFileDialog -Title "PSTkUI 保存 $PID" -DefaultExtension '.txt' -FileType @{ 'テキスト' = '*.txt' }).Count 0
    Start-DialogResponse "PSTkUI 色 $PID" 2 'Cancel'
    Assert-Equal @(Show-TkColorDialog -Title "PSTkUI 色 $PID" -InitialColor '#112233').Count 0
}

Test-Case 'The save dialog returns a path in the format of the platform' {
    $root = New-Tk
    $name = "pstkui-$PID-保存.txt"
    Start-DialogResponse "PSTkUI 保存先 $PID" 1 'Save'
    $path = Show-TkSaveFileDialog -Title "PSTkUI 保存先 $PID" -InitialDirectory ([IO.Path]::GetTempPath()) -InitialFile $name
    Assert-Equal $path (Join-Path ([IO.Path]::GetTempPath()) $name)
}

Test-Case 'File types are converted to the format of Tk' {
    $module = Get-Module PSTkUI
    $list = & $module { ConvertTo-TkFileType ([ordered]@{ 'A B' = '*.txt', 'md', '.log'; 'All' = '*.*' }) }
    $root = New-Tk
    Assert-Equal $root.App.Call('join', @($list, '/')[0], '/') '{A B} {.txt .md .log}/All *'
}

Test-Case 'Input dialog' {
    $root = New-Tk
    $press = {
        param([string]$Text, [string]$Key)
        $root = $root   # GetNewClosure only captures variables of the current scope
        $null = $root.After(300, {
                $window = $root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkToplevel] }
                $entry = $window.WinfoChildren()[0].WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkEntry] }
                if ($Text) { $entry.Set($Text) }
                $entry.FocusForce()
                $window.EventGenerate($Key)
            }.GetNewClosure())
    }
    & $press '太郎' '<Return>'
    Assert-Equal (Show-TkInputDialog '名前') '太郎'
    & $press '' '<Return>'
    Assert-Equal (Show-TkInputDialog '名前' -Default '既定') '既定'
    & $press '入力' '<Escape>'
    Assert-Equal @(Show-TkInputDialog '名前').Count 0
}

Test-Case 'exit in a callback ends the script' {
    $result = Invoke-NewProcess '$r = New-Tk; $null = $r.After(50, { exit 7 }); Start-TkMainLoop $r; "not reached"'
    Assert-Equal @($result.ExitCode, $result.Output) @(7, '')
}

Test-Case 'The process exits normally with a window left open' {
    $result = Invoke-NewProcess '$r = New-Tk; $b = New-TtkButton $r -Command { 1 }; $r.Bind("<Destroy>", { "x" }); $b.Bind("<Destroy>", { "x" }); $b.Pack(); $r.Update(); "ok"'
    Assert-Equal @($result.ExitCode, $result.Output) @(0, 'ok')
}

Test-Case 'Callbacks can read local variables of a function' {
    $result = Invoke-NewProcess @'
function Show-Window {
    $text = 'ローカル'
    $out = @{}
    $r = New-Tk
    $null = $r.After(20, { $out.Value = $text; $r.Destroy() })
    Start-TkMainLoop $r
    $out.Value.Length
}
Show-Window
'@
    Assert-Equal @($result.ExitCode, $result.Output) @(0, '4')
}

Test-Case 'All sources are UTF-8 with a BOM (5.1 garbles non-ASCII text otherwise)' {
    $files = Get-ChildItem -Path (Join-Path $PSScriptRoot '..') -Recurse -File -Include *.ps1, *.psm1, *.psd1, *.cs
    foreach ($file in $files) {
        $bytes = [IO.File]::ReadAllBytes($file.FullName)
        $hasBom = $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
        Assert-True $hasBom "BOM missing: $($file.FullName)"
    }
}

Test-Case 'The runtimes for all platforms are complete and include their licenses' {
    $files = @{
        'win-x64' = 'bin/tcl86.dll', 'bin/tk86.dll', 'bin/zlib1.dll'
        'linux-x64' = 'bin/tclsh8.6', 'lib/libtcl8.6.so', 'lib/libtk8.6.so', 'lib/libz.so.1', 'lib/libXft.so.2', 'LICENSE.libxft.txt'
        'osx-x64' = 'bin/tclsh8.6', 'lib/libtcl8.6.dylib', 'lib/libtk8.6.dylib', 'lib/libz.1.dylib'
    }
    $files['linux-arm64'] = $files['linux-x64']
    $files['osx-arm64'] = $files['osx-x64']
    foreach ($platform in $files.Keys) {
        foreach ($name in $files[$platform] + @('lib/tcl8.6/init.tcl', 'lib/tk8.6/tk.tcl', 'LICENSE.tcltk.txt', 'LICENSE.zlib.txt')) {
            Assert-True (Test-Path -LiteralPath (Join-Path $PSScriptRoot "../PSTkUI/runtime/$platform/$name")) "$platform/$name"
        }
    }
}

Complete-Test
