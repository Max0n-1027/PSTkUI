# Tcl/Tk in a separate process, as used on Linux and macOS.
# On Windows, set PSTKUI_TCLSH to a tclsh with Tk 8.6 (such as the one in Git for Windows) to run these tests.
. (Join-Path $PSScriptRoot 'TestHelper.ps1')
if ($onWindows -and -not $env:PSTKUI_TCLSH) { Complete-Test }

function Get-HostProcess {
    Get-Process | Where-Object { $_.ProcessName -like 'tclsh*' -and $_.Id -eq $script:HostId }
}

function New-TestWindow {
    $root = New-Tk
    $script:HostId = [int]$root.Eval('pid')
    $root
}

Test-Case 'All windows share one process, which ends with the last window' {
    $first = New-TestWindow
    $second = New-Tk
    Assert-Equal ([int]$second.Eval('pid')) $script:HostId
    $first.Destroy()
    Assert-True (Get-HostProcess) 'ended too early'
    $second.Destroy()
    Assert-True (-not (Get-HostProcess)) 'still running'
}

Test-Case 'Quoting of list elements matches Tcl' {
    $root = New-TestWindow
    foreach ($items in @('a b', 'c'), @('', '#x', '{'), @('}', '\', '"', '$x', '[y]'), @("a`nb", "`t", ';', 'a\ b', '{}'), @('#', @('#', @('x y', '')))) {
        $list = $root.App.CallList('list', $items)
        Assert-Equal $list.Count 1
        # Rebuilding the list in Tcl gives its canonical form.
        $elements = $root.App.SplitList($list[0])
        Assert-Equal $elements.Count $items.Count
        for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i] -is [string]) { Assert-Equal $elements[$i] $items[$i] } }
    }
}

Test-Case 'Large values are transferred completely' {
    $root = New-TestWindow
    $text = 'あいうえお' * 200000
    Assert-True ($root.App.Call('set', 'x', $text) -ceq $text)
    Assert-Equal $root.Eval('string length $x') 1000000
}

Test-Case 'puts does not disturb the communication' {
    $result = Invoke-NewProcess '$r = New-Tk; $null = $r.Eval("puts first; puts -nonewline stdout second; puts stderr {}"); $r.Destroy()'
    Assert-Equal @($result.ExitCode, $result.Output) @(0, 'first|second')
}

Test-Case 'Losing the process is reported and closes the window' {
    $root = New-TestWindow
    $value = New-TkStringVar 'x'
    $null = $root.After(50, { Stop-Process -Id $script:HostId -Force })
    Assert-Throws { Start-TkMainLoop $root } 'ended unexpectedly'
    Assert-Throws { $root.Title('x') } 'already been closed'
    Assert-Equal $value.Value ''
    $root = New-TestWindow
    Assert-True $root.WinfoExists()
}

Test-Case 'Stopping the pipeline closes dialogs that Tk is waiting for' {
    $shell = [powershell]::Create()
    $null = $shell.AddScript({
            param($Module)
            Import-Module $Module
            $root = New-Tk
            $root.Eval('proc wait_forever {} { toplevel .t; bind .t <Destroy> {set ::done 1}; vwait ::done }')
            $root.Eval('wait_forever')
        }).AddArgument((Join-Path $PSScriptRoot '../PSTkUI/PSTkUI.psd1'))
    $handle = $shell.BeginInvoke()
    Start-Sleep -Milliseconds 2500
    Assert-True (-not $handle.IsCompleted) 'ended too early'
    $stop = $shell.BeginStop($null, $null)
    Assert-True $stop.AsyncWaitHandle.WaitOne(3000) 'did not stop'
}

Test-Case 'A missing or unusable tclsh is reported' {
    $saved = $env:PSTKUI_TCLSH
    try {
        $env:PSTKUI_TCLSH = Join-Path $PSScriptRoot 'no-such-tclsh'
        $result = Invoke-NewProcess 'try { New-Tk } catch { "$_" }'
        Assert-True ($result.Output -match 'no-such-tclsh') $result.Output
    }
    finally { $env:PSTKUI_TCLSH = $saved }
}

Complete-Test
