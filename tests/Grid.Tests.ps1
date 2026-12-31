# Out-TkGridView
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

# Calls internal functions of the module.
function New-Table($Items) {
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($item in $Items) { $list.Add($item) }
    & (Get-Module PSTkUI) { New-GridTable $args[0] } $list
}
function Get-Cell($Table, [int[]]$Rows, [int]$Column) { foreach ($row in $Rows) { $Table.Text($row)[$Column] } }

function Get-Descendant($Widget) { foreach ($child in $Widget.WinfoChildren()) { $child; Get-Descendant $child } }

# Runs Show, which opens a grid view, and Operation while it is open. Closes the window if Operation did not.
function Invoke-Grid([scriptblock]$Show, [scriptblock]$Operation) {
    $root = New-Tk
    $gridErrors = Watch-CallbackError $root
    $null = $root.After(50, {
            $window = $root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkToplevel] }
            $all = @(Get-Descendant $window)
            $tree = $all | Where-Object { $_ -is [PSTkUI.TtkTreeview] }
            $search = $all | Where-Object { $_ -is [PSTkUI.TkEntry] }
            $status = @($all | Where-Object { $_.TclType -eq 'ttk::label' })[1]
            $buttons = @($all | Where-Object { $_ -is [PSTkUI.TkButton] })
            $menu, $columnMenu = $all | Where-Object { $_ -is [PSTkUI.TkMenu] }
            try { . $Operation } catch { $null = $gridErrors.Add($_) }
            if ($root.WinfoExists() -and $window.WinfoExists()) { $window.Destroy() }
        })
    & $Show
    if ($gridErrors.Count) { throw "$($gridErrors[0]) $($gridErrors[0].InvocationInfo.PositionMessage)" }
    Assert-True $root.WinfoExists() 'the parent window was closed'
    $root.Destroy()
}

# Presses a key until Condition is true. Keys only arrive while the window has the focus, which parallel tests may take away.
function Send-Key($Widget, [string]$Key, [scriptblock]$Condition) {
    $deadline = (Get-Date).AddSeconds(5)
    do {
        # Handling events in between could already take the focus away again.
        $Widget.FocusForce()
        $Widget.EventGenerate($Key)
        if (& $Condition) { return }
        $Widget.App.Root.Update()
        Start-Sleep -Milliseconds 50
    } while ((Get-Date) -lt $deadline)
    throw "$Key had no effect"
}

$people = @(
    [pscustomobject]@{ Name = 'Carol'; Age = 9; Joined = [datetime]'2024-02-01' }
    [pscustomobject]@{ Name = 'alice'; Age = 41; Joined = [datetime]'2023-11-20' }
    [pscustomobject]@{ Name = 'Bob Lee'; Age = 100; Joined = $null }
)

Test-Case 'Columns are the same as in Format-Table' {
    $expected = if ($PSVersionTable.PSEdition -eq 'Desktop') { 'Handles', 'NPM(K)', 'PM(K)', 'WS(K)', 'CPU(s)', 'Id', 'SI', 'ProcessName' }
    else { 'NPM(K)', 'PM(M)', 'WS(M)', 'CPU(s)', 'Id', 'SI', 'ProcessName' }
    $process = Get-Process -Id $PID
    $table = New-Table @($process)
    Assert-Equal $table.Columns.Name $expected
    Assert-Equal (Get-Cell $table 0 ([array]::IndexOf($expected, 'Id'))) $PID
    Assert-Equal (Get-Cell $table 0 ([array]::IndexOf($expected, 'NPM(K)'))) ([long]($process.NPM / 1024))
    Assert-Equal (New-Table @(@{ a = 1 }.GetEnumerator())).Columns.Name @('Name', 'Value')
    Assert-Equal (New-Table $people).Columns.Name @('Name', 'Age', 'Joined')
    # Objects with different properties
    Assert-Equal (New-Table @([pscustomobject]@{ A = 1 }, [pscustomobject]@{ B = 2 })).Columns.Name @('A', 'B')
    $data = New-Object System.Data.DataTable
    $null = $data.Columns.Add('City')
    $null = $data.Rows.Add('Kyoto')
    Assert-Equal (New-Table @($data.Rows)).Columns.Name 'City'
    $xml = [xml]'<list><item id="1">a</item><item id="2" new="yes">b</item></list>'
    Assert-Equal (New-Table @($xml.list.item)).Columns.Name @('id', '#text', 'new')
}

Test-Case 'Files are sorted by size and date, not by their text' {
    $folder = Join-Path ([IO.Path]::GetTempPath()) "pstkui-grid-$PID"
    $null = New-Item -ItemType Directory $folder
    try {
        foreach ($size in 5, 1000, 20) { [IO.File]::WriteAllBytes((Join-Path $folder "$size.bin"), (New-Object byte[] $size)) }
        (Get-Item (Join-Path $folder '5.bin')).LastWriteTime = [datetime]'2009-12-31 23:00'
        (Get-Item (Join-Path $folder '20.bin')).LastWriteTime = [datetime]'2010-01-02 01:00'
        $table = New-Table @(Get-ChildItem $folder)
        $columns = @($table.Columns.Name)
        $name = [array]::IndexOf($columns, 'Name')
        # PowerShell shows other columns on Linux and macOS.
        $length = [array]::IndexOf($columns, $(if ($onWindows) { 'Length' } else { 'Size' }))
        Assert-Equal (Get-Cell $table $table.Find('', $length, $false) $name) @('5.bin', '20.bin', '1000.bin')
        Assert-Equal (Get-Cell $table $table.Find('', [array]::IndexOf($columns, 'LastWriteTime'), $true) $name) @('1000.bin', '20.bin', '5.bin')
    }
    finally { Remove-Item -LiteralPath $folder -Recurse }
}

Test-Case 'Plain values are shown as they are' {
    $table = New-Table @(10, 9, 100)
    Assert-Equal $table.Columns.Name 'Value'
    Assert-True $table.Columns[0].AlignRight
    Assert-Equal (Get-Cell $table $table.Find('', 0, $false) 0) @(9, 10, 100)
    $table = New-Table @('text', 1, (New-Object Version 1, 2))
    Assert-Equal $table.Columns.Name @('Value', 'Type')
    Assert-Equal $table.Text(2) @('1.2', 'Version')
}

Test-Case 'Cells contain one line of plain text' {
    $escape = [char]27
    $table = New-Table @([pscustomobject]@{
            Lines = "a`r`nb"; Array = 1..9; Table = @{ k = 'v' }; Null = $null; Color = "$escape[32mgreen$escape[0m"; Object = [pscustomobject]@{ x = 1 }
        })
    Assert-Equal $table.Text(0) @('a b', '{1, 2, 3, 4...}', '{k=v}', '', 'green', '@{x=1}')
}

Test-Case 'A failing property leaves its cell empty' {
    $item = [pscustomobject]@{ A = 1 } | Add-Member ScriptProperty Broken { throw 'broken' } -PassThru
    Assert-Equal (New-Table @($item)).Text(0) @('1', '')
}

Test-Case 'Filter' {
    $table = New-Table $people
    $cases = [ordered]@{
        '' = 'Carol|alice|Bob Lee'; 'AL' = 'alice'; 'o l' = 'Carol|Bob Lee'; '"b l"' = 'Bob Lee'
        'name:o' = 'Carol|Bob Lee'; 'Age:1' = 'alice|Bob Lee'; 'age:1 name:"b l"' = 'Bob Lee'; 'name:' = 'Carol|alice|Bob Lee'
        'other:o' = ''; '"bob le' = 'Bob Lee'; 'xyz' = ''
    }
    foreach ($filter in $cases.Keys) {
        $actual = @(Get-Cell $table $table.Find($filter, -1, $false) 0) -join '|'
        Assert-Equal "$filter -> $actual" "$filter -> $($cases[$filter])"
    }
    # A colon only has a special meaning after the name of a column.
    Assert-Equal (New-Table @('C:\Windows', 'D:\')).Find('c:\', -1, $false) 0
}

Test-Case 'Sorting uses the type of the values and keeps the order of equal ones' {
    $table = New-Table $people
    Assert-Equal $table.Find('', 0, $false) @(1, 2, 0)
    Assert-Equal $table.Find('', 1, $true) @(2, 1, 0)
    Assert-Equal $table.Find('', 2, $false) @(2, 1, 0)
    # Numbers in CSV files are texts.
    $table = New-Table @("n,v`na,10`nb,9`nc,-1.5`nd,9" | ConvertFrom-Csv)
    Assert-Equal $table.Find('', 1, $false) @(2, 1, 3, 0)
    Assert-Equal $table.Find('', 1, $true) @(0, 1, 3, 2)
    Assert-Equal @($table.Columns.AlignRight) @($false, $true)
}

Test-Case 'Filter, sort and choose columns in the window' {
    $result = Invoke-Grid { $people | Out-TkGridView 'People' -Wait } {
        Assert-Equal $window.Title() 'People'
        Assert-Equal $buttons.Count 0
        Assert-Equal $tree.Children() @(0, 1, 2)
        Assert-Equal $tree.Values(2) @('Bob Lee', '100', '')
        Assert-Equal $status['text'] '3 of 3 items'

        $tree.SelectionSet(0, 1)
        $search.Set('name:l')
        $search.Set('name:a')
        Assert-Equal $tree.Children() @(0, 1)
        $search.Set('alice')
        Assert-Equal $status['text'] '1 of 3 items'
        Assert-Equal $tree.Selection() 1
        $search.Set('')
        Assert-Equal $tree.Selection() 1

        $null = $root.App.Call($tree.Heading('c1', 'command'))
        Assert-Equal $tree.Children() @(0, 1, 2)
        Assert-Equal $tree.Heading('c1', 'text') "Age $([char]0x25B2)"
        $null = $root.App.Call($tree.Heading('c1', 'command'))
        Assert-Equal $tree.Children() @(2, 1, 0)
        $null = $root.App.Call($tree.Heading('c0', 'command'))
        Assert-Equal $tree.Children() @(1, 2, 0)
        Assert-Equal @($tree.Heading('c0', 'text'), $tree.Heading('c1', 'text')) @("Name $([char]0x25B2)", 'Age')

        $null = $columnMenu.Invoke(1)
        Assert-Equal $tree['displaycolumns'] 'c0 c2'
        $null = $columnMenu.Invoke(2)
        $null = $columnMenu.Invoke(0)
        Assert-Equal $tree['displaycolumns'] 'c0'
        $null = $columnMenu.Invoke(1)
        Assert-Equal $tree['displaycolumns'] 'c0 c1'
    }
    Assert-Equal @($result).Count 0
}

Test-Case 'A table with many columns stays on the screen' {
    $item = [ordered]@{}
    foreach ($i in 1..60) { $item["Column$i"] = 'x' * 30 }
    Invoke-Grid { [pscustomobject]$item | Out-TkGridView -Wait } {
        Assert-True (Wait-Condition $window { $window.WinfoRootX() -ge 0 }) "x = $($window.WinfoRootX())"
        Assert-True ($window.WinfoRootX() + $window.WinfoWidth() -le $window.WinfoScreenWidth()) "width = $($window.WinfoWidth())"
    }
}

Test-Case 'Copy rows and open the menu with the right mouse button' {
    Invoke-Grid { $people | Out-TkGridView -Wait } {
        # Keep the clipboard of the user, and do not open a menu that waits for a click.
        $null = $root.Eval('proc clipboard args { lappend ::copied $args }; proc tk_popup args { set ::popup [lindex $args 0] }')
        Assert-True (Wait-Condition $tree { $tree.Call('bbox', 1) }) 'the rows did not appear'
        $right = if ($root.App.Call('tk', 'windowingsystem') -eq 'aqua') { '<Button-2>' } else { '<Button-3>' }
        $x, $y, $null = $tree.SplitList($tree.Call('bbox', 1))
        $tree.EventGenerate($right, @{ x = [int]$x + 2; y = [int]$y + 2 })
        Assert-Equal $root.Eval('set ::popup') $menu.Path
        Assert-Equal $tree.Selection() 1
        # A selection that contains the row is kept.
        $tree.SelectionSet(0, 1)
        $tree.EventGenerate($right, @{ x = [int]$x + 2; y = [int]$y + 2 })
        Assert-Equal $tree.Selection() @(0, 1)
        $null = $columnMenu.Invoke(2)
        $null = $menu.Invoke(0)
        Assert-Equal $root.Eval('lindex $::copied end end') "Name`tAge`nCarol`t9`nalice`t41"
    }
}

Test-Case 'A double click selects one object' {
    $result = Invoke-Grid { $people | Out-TkGridView -OutputMode Single } {
        Assert-True (Wait-Condition $tree { $tree.Call('bbox', 1) }) 'the rows did not appear'
        $x, $y, $null = $tree.SplitList($tree.Call('bbox', 1))
        # Without a time, the clicks could be too far apart on a busy computer.
        $position = @{ x = [int]$x + 2; y = [int]$y + 2; time = 1000 }
        foreach ($name in '<Button-1>', '<ButtonRelease-1>', '<Button-1>') { $tree.EventGenerate($name, $position) }
        Assert-True (-not $window.WinfoExists()) 'the window is still open'
    }
    Assert-Equal $result.Name 'alice'
}

Test-Case 'Select several objects' {
    $result = Invoke-Grid { $people | Out-TkGridView -PassThru } {
        Assert-Equal $window.Title() '$result = Invoke-Grid { $people | Out-TkGridView -PassThru } {'
        $cancel, $ok = $buttons
        Assert-Equal @($cancel['text'], $ok['text']) @('Cancel', 'OK')
        Assert-True $ok.InState('disabled')
        $null = $menu.Invoke(1)
        $root.Update()
        Assert-Equal $tree.Selection() @(0, 1, 2)
        $tree.SelectionRemove(1)
        $root.Update()
        Assert-True $ok.InState('!disabled')
        $null = $ok.Invoke()
        Assert-True (-not $window.WinfoExists()) 'the window is still open'
    }
    Assert-Equal @($result).Count 2
    Assert-True ([object]::ReferenceEquals($result[0], $people[0]) -and [object]::ReferenceEquals($result[1], $people[2]))
}

Test-Case 'Select one object with the keyboard' {
    $result = Invoke-Grid { Out-TkGridView -InputObject $people -OutputMode Single } {
        Assert-Equal $tree['selectmode'] 'browse'
        $search.Set('a')
        # Nothing is selected yet, so the window stays open.
        $script:pressed = $false
        $search.Bind('<Return>', { $script:pressed = $true })
        Send-Key $search '<Return>' { $script:pressed }
        Assert-True $window.WinfoExists()
        Send-Key $search '<Down>' { $tree.Selection() }
        Assert-Equal $tree.Selection() 0
        Send-Key $tree '<Return>' { -not $window.WinfoExists() }
    }
    Assert-Equal $result.Name 'Carol'
}

Test-Case 'A window that Tk hides appears again' {
    # Tk only does this on Windows.
    if (-not $onWindows) { return }
    $null = Invoke-Grid { $people | Out-TkGridView -Wait } {
        $root.Update()
        $window.Withdraw()
        $root.Update()
        Assert-True $window.WinfoViewable() 'the window is hidden, but still blocks its parent'
        # It follows its parent, though.
        $root.Withdraw()
        $root.Update()
        Assert-True (-not $window.WinfoViewable()) 'the window is visible without its parent'
        $root.Deiconify()
        $root.Update()
        Assert-True $window.WinfoViewable() 'the window did not come back with its parent'
    }
}

Test-Case 'Cancel returns nothing' {
    foreach ($close in { Send-Key $search '<Escape>' { -not $window.WinfoExists() } }, { $null = $buttons[0].Invoke() }, { $window.Destroy() }) {
        $result = Invoke-Grid { $people | Out-TkGridView -OutputMode Multiple } {
            $tree.SelectionSet(0)
            . $close
            Assert-True (-not $window.WinfoExists()) 'the window is still open'
        }
        Assert-Equal @($result).Count 0
    }
}

Test-Case 'Dictionaries, nested arrays and empty input' {
    Invoke-Grid { [ordered]@{ one = 1; two = 2 } | Out-TkGridView -Wait } { Assert-Equal @($tree.Values(0) + $tree.Values(1)) @('one', '1', 'two', '2') }
    Invoke-Grid { , @(1, $null, 2) | Out-TkGridView -Wait } { Assert-Equal $tree.Children().Count 2 }
    foreach ($none in { @() | Out-TkGridView -Wait }, { $null | Out-TkGridView -Wait }, { Out-TkGridView -Wait }) {
        Invoke-Grid $none { Assert-Equal $status['text'] '0 of 0 items' }
    }
}

Test-Case 'Formatted input is refused' {
    Assert-Throws { Get-Process -Id $PID | Format-Table | Out-TkGridView } 'Format-Table'
}

Test-Case 'Works without a window, and leaves none behind' {
    $timer = New-Object System.Timers.Timer 150
    $null = Register-ObjectEvent $timer Elapsed -SourceIdentifier GridTimer -Action {
        $app = [PSTkUI.TkApp]::Default
        $window = if ($app) { $app.Root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkToplevel] -and $_.WinfoViewable() } }
        if ($window) { $Sender.Stop(); $window.Destroy() }
    }
    $timer.Start()
    try { Assert-Equal @(1..3 | Out-TkGridView -PassThru).Count 0 }
    finally { $timer.Stop(); Unregister-Event GridTimer }
    Assert-True ($null -eq [PSTkUI.TkApp]::Default) 'the temporary window still exists'
}

Test-Case 'Returns immediately without -Wait' {
    $result = Invoke-NewProcess @'
$people = [pscustomobject]@{ Name = 'a' }, [pscustomobject]@{ Name = 'b' }
$people | Out-TkGridView 'One'
$people | Out-TkGridView 'Two' -OutputMode None
$module = Get-Module PSTkUI
$windows = & $module { $script:GridWindow.ToArray() }
($windows | ForEach-Object { $_.InvocationStateInfo.State }) -join ','
$null -eq [PSTkUI.TkApp]::Default
# Removing the module closes the windows.
Remove-Module PSTkUI
($windows | ForEach-Object { $_.InvocationStateInfo.State }) -join ','
Import-Module $module.Path
$people | Out-TkGridView
exit 5
'@
    Assert-Equal @($result.ExitCode, $result.Output) @(5, 'Running,Running|True|Stopped,Stopped')
}

Test-Case 'Reports why the window cannot be shown' {
    $result = Invoke-NewProcess @'
[PSTkUI.TkApp]::Configure($PSScriptRoot, $null, 'no-such-tclsh')
$env:PSTKUI_TCLSH = 'no-such-tclsh'
try { 1 | Out-TkGridView; 'no error' } catch { $_.FullyQualifiedErrorId }
& (Get-Module PSTkUI) { $script:GridWindow.Count }
'@
    Assert-Equal $result.Output 'PSTkUI.Error,Out-TkGridView|0'
}

Complete-Test
