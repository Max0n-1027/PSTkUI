# Runs the scripts in examples and checks that they work without callback errors
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

# Replaces Start-TkMainLoop in the examples to operate the window briefly and close it.
function Invoke-TestLoop($Root) {
    $global:PstkUIErrors = Watch-CallbackError $Root
    $null = $Root.After(500, {
            try { . $global:PstkUIOperation } catch { $null = $global:PstkUIErrors.Add($_) }
            # Counting from the start could close the window during the operation on a busy computer.
            if ($Root.WinfoExists()) { $null = $Root.After(1000, { $Root.Destroy() }) }
        })
    PSTkUI\Start-TkMainLoop $Root
}
Set-Alias Start-TkMainLoop Invoke-TestLoop -Scope Global

function Invoke-Example([string]$Name, [scriptblock]$Operation) {
    $global:PstkUIOperation = $Operation
    $output = & (Join-Path $PSScriptRoot "..\examples\$Name.ps1")
    if ($global:PstkUIErrors.Count) { throw "$($global:PstkUIErrors[0].Exception.Message) $($global:PstkUIErrors[0].InvocationInfo.PositionMessage)" }
    $output
}

Test-Case '01-Hello' {
    Invoke-Example '01-Hello' {
        $button = $root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkButton] }
        $null = $button.Invoke()
        $null = $button.Invoke()
        Assert-Equal $count.Value 2
    }
}

Test-Case '02-Form' {
    $result = Invoke-Example '02-Form' {
        & $submit
        Assert-Equal $message.Value 'Enter a name.'
        $name.Value = '太郎'
        & $submit
    }
    Assert-Equal @($result.Name, $result.Age, $result.Department, $result.Notify) @('太郎', 20, 'Engineering', $true)
}

Test-Case '03-TextEditor' {
    Invoke-Example '03-TextEditor' {
        $text.Insert('end', "あ`nい")
        $root.Update()
        Assert-Equal $root.Title() '*Untitled - PSTkUI Editor'
        $null = $editMenu.Invoke(0)
        Assert-Equal $text.Get() ''
        $text.EditModified($false)
    }
}

Test-Case '04-Paint' {
    Invoke-Example '04-Paint' {
        # Tk ignores mouse events for windows that are not visible yet.
        Assert-True (Wait-Condition $canvas { $canvas.WinfoViewable() }) 'the window did not appear'
        $canvas.EventGenerate('<Button-1>', @{ x = 50; y = 50 })
        $canvas.EventGenerate('<B1-Motion>', @{ x = 120; y = 90 })
        Assert-Equal @($canvas.FindAll()).Count 2
    }
}

Test-Case '05-ProcessViewer' {
    Invoke-Example '05-ProcessViewer' {
        Assert-True ($tree.Children().Count -gt 10)
        $filter.Value = (Get-Process -Id $PID).ProcessName
        Assert-True ($tree.Children().Count -ge 1)
        $filter.Value = 'no such process'
        Assert-Equal $tree.Children().Count 0
        $filter.Value = ''
        $null = $root.App.Call($tree.Heading('Id', 'command'))
        $ids = @($tree.Children() | ForEach-Object { [int]$tree.Set($_, 'Id') })
        Assert-Equal $ids ($ids | Sort-Object)
    }
}

Test-Case '06-BackgroundTask' {
    Invoke-Example '06-BackgroundTask' {
        $null = $start.Invoke()
        $null = $root.After(400, {
                if ($progress.Value -le 0) { throw 'no progress' }
                $null = $cancel.Invoke()
            })
    }
}

Complete-Test
