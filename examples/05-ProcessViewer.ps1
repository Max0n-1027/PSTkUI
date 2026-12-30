# Process viewer: Treeview, filtering, sorting, a context menu and periodic updates
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI')

$root = New-Tk -Title 'Processes' -Geometry '760x520'
$filter = New-TkStringVar
$status = New-TkStringVar
$sort = @{ Column = 'Memory'; Descending = $true }

$top = New-TtkFrame $root -Padding 8 | Set-TkPack -Fill x -PassThru
New-TtkLabel $top -Text 'Filter' | Set-TkPack -Side left -PadX @(0, 6)
$search = New-TtkEntry $top -TextVariable $filter | Set-TkPack -Side left -Fill x -Expand -PassThru
New-TtkLabel $root -TextVariable $status -Padding @(8, 4) | Set-TkPack -Side bottom -Fill x

$body = New-TtkFrame $root | Set-TkPack -Fill both -Expand -PassThru
$scroll = New-TtkScrollbar $body | Set-TkPack -Side right -Fill y -PassThru
$tree = New-TtkTreeview $body -Columns @('Name', 'Id', 'Memory') -Show headings | Set-TkPack -Side left -Fill both -Expand -PassThru
Connect-TkScrollbar $scroll $tree

# Functions of this script are not visible inside GetNewClosure(), so use a variable and call it with &.
$updateList = {
    $pattern = '*' + [WildcardPattern]::Escape($filter.Value) + '*'
    $rows = @(Get-Process | Where-Object { $_.ProcessName -like $pattern } |
            Select-Object @{ n = 'Name'; e = { $_.ProcessName } }, Id, @{ n = 'Memory'; e = { [math]::Round($_.WorkingSet64 / 1MB, 1) } } |
            Sort-Object $sort.Column -Descending:$sort.Descending)
    $selected = @($tree.Selection())
    $position = $tree.Call('yview').Split(' ')[0]
    $tree.Delete($tree.Children())
    foreach ($row in $rows) {
        $null = $tree.Insert('', 'end', @{ id = $row.Id; values = @($row.Name, $row.Id, $row.Memory.ToString('N1')) })
    }
    # Keep the selection and the scroll position across updates.
    $tree.SelectionSet(@($selected | Where-Object { $tree.Exists($_) }))
    $null = $tree.Call('yview', 'moveto', $position)
    $total = [double]($rows | Measure-Object Memory -Sum).Sum
    $status.Value = "$($rows.Count) processes    Total: $($total.ToString('N0')) MB"
}

foreach ($column in @('Name', 'Name', 320, 'w'), @('Id', 'PID', 100, 'e'), @('Memory', 'Memory (MB)', 140, 'e')) {
    $key = $column[0]
    $tree.Heading($key, @{ text = $column[1]; anchor = $column[3]; command = {
                $sort.Descending = if ($sort.Column -eq $key) { -not $sort.Descending } else { $key -eq 'Memory' }
                $sort.Column = $key
                & $updateList
            }.GetNewClosure()
        })
    $tree.Column($key, @{ width = $column[2]; anchor = $column[3] })
}

$context = New-TkMenu $root
$context.AddCommand(@{ label = 'Copy PID'; command = {
            $root.ClipboardClear()
            $root.ClipboardAppend($tree.Selection() -join "`n")
        }
    })
$tree.Bind('<Button-3>', {
        $row = $tree.IdentifyRow($_.Y)
        if ($row) {
            $tree.SelectionSet($row)
            $context.Popup($_.XRoot, $_.YRoot)
        }
    })

$filter.TraceAdd('write', { & $updateList })
$refresh = {
    & $updateList
    $null = $root.After(3000, $refresh)
}
& $refresh
$search.Focus()
Start-TkMainLoop $root
