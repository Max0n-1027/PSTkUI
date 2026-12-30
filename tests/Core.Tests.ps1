# Value conversion, callbacks, variables and the event loop
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

Test-Case 'Japanese text, emoji and Tcl special characters survive a round trip' {
    $root = New-Tk
    foreach ($text in 'あいう', '😀𠮷野家', '{', '} {', '[exit] $env \', 'a"b', '-text', '#x', '', ' 前後 ', "タブ`t改行`n") {
        Assert-Equal (New-TkStringVar $text).Value $text
        Assert-Equal (New-TkLabel $root -Text $text)['text'] $text
    }
}

Test-Case 'Windows line breaks become LF' {
    $root = New-Tk
    $text = New-TkText $root
    $text.Insert('end', "a`r`nb")
    Assert-Equal $text.Get() "a`nb"
}

Test-Case 'Arrays, nested arrays, Booleans, null and numbers are converted to Tcl values' {
    $root = New-Tk
    Assert-Equal $root.App.CallList('list', @('a b', 'c'), $true, $false, $null, 1.5) @('{a b} c', '1', '0', '', '1.5')
    Assert-Equal $root.App.Call('lindex', @(@('a', 'b c'), 'd'), 0, 1) 'b c'
    Assert-Equal $root.SplitList('a {b c} {}') @('a', 'b c', '')
}

Test-Case 'Fractions are passed correctly in cultures with a decimal comma' {
    $root = New-Tk
    $culture = [Threading.Thread]::CurrentThread.CurrentCulture
    try {
        [Threading.Thread]::CurrentThread.CurrentCulture = 'de-DE'
        $value = New-TkDoubleVar 1.5
        $raw = $root.App.Call('set', $value.Name)
        $same = $value.Value -eq 1.5
    }
    finally { [Threading.Thread]::CurrentThread.CurrentCulture = $culture }
    Assert-Equal @($raw, $same) @('1.5', $true)
}

Test-Case 'exit in Tcl does not end PowerShell' {
    $root = New-Tk
    Assert-Throws { $root.Eval('exit') } 'invalid command name'
}

Test-Case 'Tk errors are thrown as exceptions' {
    $root = New-Tk
    Assert-Throws { New-TkLabel $root -Relief bogus } 'bad relief "bogus"'
    Assert-Throws { $root.Call('bogus') } 'bogus'
    Assert-Throws { New-TkLabel $root -Name 'a.b' } 'cannot contain "\."'
}

Test-Case 'Command script blocks can use $this and return a value' {
    $root = New-Tk
    $seen = @{}
    $button = New-TkButton $root -Command { $seen.This = $this; 'noise'; '結果' }
    Assert-Equal $button.Invoke() '結果'
    Assert-Equal $seen.This.Path $button.Path
}

Test-Case 'Callbacks with arguments receive $_ and $args' {
    $root = New-Tk
    $seen = @{}
    $scale = New-TkScale $root -From 0 -To 10 -Command { $seen.Item = $_; $seen.Args = $args[0] }
    $scale.Pack()
    $root.Update()
    $scale.Set(7)
    $root.Update()
    Assert-Equal @($seen.Item, $seen.Args) @(7, 7)
}

Test-Case 'Callback errors are reported and the application keeps running' {
    $root = New-Tk
    $errors = Watch-CallbackError $root
    $button = New-TkButton $root -Command { throw '失敗' }
    $null = $button.Invoke()
    $null = $button.Invoke()
    Assert-Equal $errors.Count 2
    Assert-Equal $errors[0].Exception.Message '失敗'
    Assert-True ($errors[0].InvocationInfo.ScriptLineNumber -gt 0)
}

Test-Case 'Callbacks are released when they are replaced or destroyed' {
    $root = New-Tk
    $before = $root.App.CallbackCount
    $frame = New-TkFrame $root
    $button = New-TkButton $frame -Command { 1 }
    foreach ($i in 1..5) { $button.Configure(@{ command = { 2 } }); $button.Bind('<Enter>', { 3 }) }
    Assert-Equal ($root.App.CallbackCount - $before) 2
    Assert-Equal $button.Invoke() 2
    $button.Unbind('<Enter>')
    Assert-Equal ($root.App.CallbackCount - $before) 1
    Assert-Throws { $button.Configure(@{ command = { 9 }; relief = 'bogus' }) } 'bad relief'
    Assert-Equal ($root.App.CallbackCount - $before) 1
    $frame.Destroy()
    $root.Update()
    Assert-Equal ($root.App.CallbackCount - $before) 0
}

Test-Case '<Destroy> handlers run while the widget is being destroyed' {
    $root = New-Tk
    $seen = @{ Count = 0 }
    $errors = Watch-CallbackError $root
    $label = New-TkLabel $root
    $label.Bind('<Destroy>', { $seen.Count++; $seen.Path = $_.Widget.Path })
    $label.Destroy()
    $root.Update()
    Assert-Equal @($seen.Count, $seen.Path, $errors.Count) @(1, $label.Path, 0)
}

Test-Case 'The name of a destroyed widget can be reused inside a callback' {
    $root = New-Tk
    $seen = @{ Clicked = 0 }
    $old = New-TkButton $root -Name item -Command { 'old' }
    $switch = New-TkButton $root -Command {
        $old.Destroy()
        $seen.New = New-TkButton $root -Name item -Command { $seen.Clicked++ }
    }
    $null = $switch.Invoke()
    $root.Update()
    $null = $seen.New.Invoke()
    Assert-Equal $seen.Clicked 1
}

Test-Case 'Variable types' {
    $root = New-Tk
    $int = New-TkIntVar 5
    $int.Value++
    Assert-True ($int.Value -is [int] -and $int.Value -eq 6)
    $double = New-TkDoubleVar 0.25
    Assert-True ($double.Value -is [double] -and $double.Value -eq 0.25)
    $bool = New-TkBooleanVar $true
    Assert-True ($bool.Value -is [bool] -and $bool.Value)
    $bool.Set($false)
    Assert-True (-not $bool.Get())
    Assert-Equal (New-TkStringVar).Value ''
    Assert-Equal (New-TkIntVar).Value 0
}

Test-Case 'Variables and widgets stay in sync' {
    $root = New-Tk
    $name = New-TkStringVar '最初'
    $entry = New-TtkEntry $root -TextVariable $name
    Assert-Equal $entry.Get() '最初'
    $entry.Set('変更')
    Assert-Equal $name.Value '変更'
    $flag = New-TkBooleanVar $false
    $check = New-TtkCheckbutton $root -Variable $flag
    $null = $check.Invoke()
    Assert-Equal $flag.Value $true
}

Test-Case 'Tracing variables' {
    $root = New-Tk
    $seen = @{ Count = 0 }
    $value = New-TkStringVar
    $value.TraceAdd('write', { $seen.Count++ })
    $value.Value = 'a'
    $value.Value = 'b'
    $value.TraceClear()
    $value.Value = 'c'
    Assert-Equal $seen.Count 2
}

Test-Case 'Variables remain usable after the window is closed' {
    $root = New-Tk
    $name = New-TkStringVar '値'
    $count = New-TkIntVar 3
    $label = New-TkLabel $root
    $root.Destroy()
    Assert-Equal @($name.Value, $count.Value) @('値', 3)
    $count.Value = 4
    Assert-Equal $count.Value 4
    Assert-Throws { $label.Configure(@{ text = 'x' }) } 'already been closed'
    Assert-Equal $label.WinfoExists() $false
}

Test-Case 'After runs once and can be cancelled with AfterCancel' {
    $root = New-Tk
    $seen = @{ Run = 0; Cancelled = 0 }
    $before = $root.App.CallbackCount
    $null = $root.After(20, { $seen.Run++ })
    $id = $root.After(20, { $seen.Cancelled++ })
    $root.AfterCancel($id)
    $null = $root.After(150, { $root.Quit() })
    $root.MainLoop()
    Assert-Equal @($seen.Run, $seen.Cancelled, ($root.App.CallbackCount - $before)) @(1, 0, 0)
}

Test-Case 'MainLoop returns on Quit, can be resumed, and returns when the window is closed' {
    $root = New-Tk
    foreach ($i in 1..2) {
        $null = $root.After(10, { $root.Quit() })
        Start-TkMainLoop $root
        Assert-True $root.WinfoExists()
    }
    $null = $root.After(10, { $root.Destroy() })
    Start-TkMainLoop $root
    Assert-True $root.App.IsDestroyed
}

Test-Case 'WaitVariable and WaitWindow' {
    $root = New-Tk
    $value = New-TkStringVar
    $null = $root.After(30, { $value.Value = '完了' })
    $root.WaitVariable($value)
    Assert-Equal $value.Value '完了'
    $window = New-TkToplevel $root
    $null = $root.After(30, { $window.Destroy() })
    $root.WaitWindow($window)
    Assert-Equal $window.WinfoExists() $false
}

Test-Case 'Register-ObjectEvent actions run during the event loop' {
    $root = New-Tk
    $global:PstkUISeen = $false
    $timer = New-Object Timers.Timer 30
    $timer.AutoReset = $false
    $job = Register-ObjectEvent $timer Elapsed -Action { $global:PstkUISeen = $true }
    $timer.Start()
    $null = $root.After(500, { $root.Quit() })
    $root.MainLoop()
    $job | Stop-Job -PassThru | Remove-Job
    Assert-True $global:PstkUISeen
}

Test-Case 'Several root windows work independently' {
    $first = New-Tk 'A'
    $second = New-Tk 'B'
    $label = New-TkLabel $second -Text 'b'
    $first.Destroy()
    Assert-Equal $label['text'] 'b'
    Assert-Equal $second.Title() 'B'
}

Test-Case 'Use from another thread fails with a clear error' {
    $root = New-Tk
    $shell = [powershell]::Create().AddScript({ param($r) $ErrorActionPreference = 'Stop'; $r.Title('x') }).AddArgument($root)
    try { Assert-Throws { $shell.Invoke() } 'only be used from the thread' }
    finally { $shell.Dispose() }
}

Test-Case 'Stopping the pipeline (as Ctrl+C does) ends the event loop' {
    $shell = [powershell]::Create()
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.ApartmentState = 'STA'
    $runspace.ThreadOptions = 'ReuseThread'
    $runspace.Open()
    $shell.Runspace = $runspace
    $null = $shell.AddScript({ param($m) Import-Module $m; $r = New-Tk; $r.Withdraw(); $r.MainLoop() }).AddArgument((Get-Module PSTkUI).Path.Replace('.psm1', '.psd1'))
    $handle = $shell.BeginInvoke()
    Start-Sleep -Milliseconds 1500
    Assert-True (-not $handle.IsCompleted) 'ended too early'
    $stop = $shell.BeginStop($null, $null)
    Assert-True $stop.AsyncWaitHandle.WaitOne(3000) 'did not stop'
    $runspace.Dispose()
}

Test-Case 'Remove-Module closes the windows' {
    $root = New-Tk
    Remove-Module PSTkUI
    Import-Module (Join-Path $PSScriptRoot '..\PSTkUI\PSTkUI.psd1')
    Assert-True $root.App.IsDestroyed
}

Complete-Test
