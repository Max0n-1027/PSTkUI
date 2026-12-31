# A Tk version of Out-GridView. GridTable.cs holds the data.

function Out-TkGridView {
    <#
    .SYNOPSIS
        Shows objects in a table that can be filtered and sorted. Equivalent of Out-GridView, on all platforms.
    .DESCRIPTION
        The columns are the same as in Format-Table. The window appears after all objects have arrived.
        By default, the command returns while the window stays open. The window closes when PowerShell exits.
        With -PassThru, -OutputMode or -Wait, it waits until the window is closed.
        Type words into the filter to show only the rows that contain all of them. 'Name:power' only searches
        the Name column, and quotes keep words together. Click a column heading to sort by it.
        Right-click the table to copy rows or to choose the columns. Copied rows can be pasted into a spreadsheet.
    .PARAMETER InputObject
        The objects to show. Usually they come from the pipeline.
    .PARAMETER Title
        Text of the title bar. By default, it is the command line.
    .PARAMETER Wait
        Waits until the window is closed. Use it at the end of a script, which would close the window otherwise.
    .PARAMETER OutputMode
        Single and Multiple add an OK button, which returns the selected objects. None only shows them.
    .PARAMETER PassThru
        Returns the selected objects. Same as -OutputMode Multiple.
    .PARAMETER Parent
        The parent window while waiting. If omitted, the first window created is used.
    .EXAMPLE
        Get-Process | Out-TkGridView
    .EXAMPLE
        Get-Service | Out-TkGridView -Title 'Services to restart' -PassThru | Restart-Service
    .EXAMPLE
        $file = Get-ChildItem *.log | Out-TkGridView -OutputMode Single
    .EXTERNALHELP ..\PSTkUI-help.xml
    #>
    [CmdletBinding(DefaultParameterSetName = 'PassThru', PositionalBinding = $false)]
    [OutputType([object])]
    param(
        [Parameter(ValueFromPipeline = $true)]
        [AllowNull()]
        [psobject]$InputObject,
        [Parameter(Position = 0)]
        [string]$Title,
        [Parameter(ParameterSetName = 'Wait')]
        [switch]$Wait,
        [Parameter(ParameterSetName = 'OutputMode')]
        [ValidateSet('None', 'Single', 'Multiple')]
        [string]$OutputMode = 'None',
        [Parameter(ParameterSetName = 'PassThru')]
        [switch]$PassThru,
        [PSTkUI.TkWidget]$Parent
    )
    begin { $items = New-Object System.Collections.Generic.List[object] }
    process {
        # Like Format-Table, show the entries of a dictionary, which the pipeline does not enumerate.
        if ($InputObject -is [System.Collections.IDictionary]) { $InputObject = @($InputObject.GetEnumerator()) }
        foreach ($item in $InputObject) {
            if ($null -eq $item) { continue }
            if ($item.PSObject.TypeNames[0] -like 'Microsoft.PowerShell.Commands.Internal.Format.*') {
                $PSCmdlet.ThrowTerminatingError((New-Object System.Management.Automation.ErrorRecord (
                            New-Object ArgumentException ([PSTkUI.Messages]::Get('GridFormattedInput'))), 'PSTkUI.Error', 'InvalidData', $null))
            }
            $items.Add($item)
        }
    }
    end {
        try {
            if ($PassThru) { $OutputMode = 'Multiple' }
            if (-not $Title) { $Title = $MyInvocation.Line.Trim() }
            if (-not $Title) { $Title = $MyInvocation.MyCommand.Name }
            $table = New-GridTable $items
            if (-not $Wait -and $OutputMode -eq 'None') { Start-GridWindow $table $Title; return }
            # Clean up the window completely before the next command in the pipeline continues.
            $rows = @(Show-GridWindow $table $Title $OutputMode $Parent)
            foreach ($row in $rows) { $table.Source($row) }
        }
        catch { $PSCmdlet.ThrowTerminatingError((ConvertTo-TkErrorRecord $_)) }
    }
}

# Reads the cells of all objects. The columns depend on the first object, as in Format-Table.
function New-GridTable([System.Collections.Generic.List[object]]$Items) {
    # Script blocks in format definitions are not written for strict mode.
    Set-StrictMode -Off
    $table = New-Object PSTkUI.GridTable
    $first = if ($Items.Count) { $Items[0] }
    if ($null -eq $first -or $table.AddValueColumns($Items)) { }
    elseif ($view = Get-GridView $first) {
        $cells = $view.Rows[0].Columns
        for ($i = 0; $i -lt $cells.Count; $i++) {
            $entry = $cells[$i].DisplayEntry
            $isScript = "$($entry.ValueType)" -eq 'ScriptBlock'
            $name = if ($i -lt $view.Headers.Count) { $view.Headers[$i].Label }
            if (-not $name) { $name = $entry.Value.Trim() }
            $right = "$($cells[$i].Alignment)" -eq 'Right' -or ($i -lt $view.Headers.Count -and "$($view.Headers[$i].Alignment)" -eq 'Right')
            if ($isScript) { $table.AddColumn($name, $null, [scriptblock]::Create($entry.Value), $right) }
            else { $table.AddColumn($name, $entry.Value, $null, $right) }
        }
    }
    else {
        $names = $first.PSStandardMembers.DefaultDisplayPropertySet.ReferencedPropertyNames
        if ($names) { foreach ($name in $names) { $table.AddColumn($name, $name, $null, $false) } }
        else { $table.AddPropertyColumns($Items) }
    }
    foreach ($item in $Items) { $table.AddRow($item) }
    $table.Complete()
    $table
}

# Returns the table that Format-Table uses for the type of an object, if there is one.
function Get-GridView($InputObject) {
    $names = @($InputObject.PSObject.TypeNames)
    $patterns = $names | ForEach-Object { [WildcardPattern]::Escape($_) }
    # Without the version, definitions that need a recent PowerShell are left out.
    $definitions = @(Get-FormatData -TypeName $patterns -PowerShellVersion $PSVersionTable.PSVersion)
    foreach ($name in $names) {
        foreach ($definition in $definitions) {
            if ($definition.TypeNames -notcontains $name) { continue }
            foreach ($view in $definition.FormatViewDefinition) {
                if ($view.Control -is [System.Management.Automation.TableControl]) { return $view.Control }
            }
        }
    }
}

# Shows a table and waits until the window is closed. Returns the numbers of the selected rows.
function Show-GridWindow([PSTkUI.GridTable]$Table, [string]$Title, [string]$OutputMode, [PSTkUI.TkWidget]$Parent, [Threading.EventWaitHandle]$Ready) {
    Invoke-WithDialogParent $Parent {
        param($Owner)
        # Callbacks run in a different scope, so share values through a reference type.
        $state = @{ Result = @(); Sort = -1; Descending = $false; Shown = @(0..$Table.Columns.Count | Select-Object -SkipLast 1) }
        $window = New-TkToplevel $Owner
        $window.Withdraw()
        $window.Title($Title)

        $top = New-TtkFrame $window -Padding 8 | Set-TkPack -Fill x -PassThru
        New-TtkLabel $top -Text ([PSTkUI.Messages]::Get('GridFilter')) | Set-TkPack -Side left -PadX @(0, 6)
        $filter = New-TkStringVar '' -Master $window
        $search = New-TtkEntry $top -TextVariable $filter | Set-TkPack -Side left -Fill x -Expand -PassThru

        $bottom = New-TtkFrame $window -Padding 8 | Set-TkPack -Side bottom -Fill x -PassThru
        $status = New-TtkLabel $bottom | Set-TkPack -Side left -PassThru

        $body = New-TtkFrame $window | Set-TkPack -Fill both -Expand -PassThru
        $ids = @(for ($i = 0; $i -lt $Table.Columns.Count; $i++) { "c$i" })
        $selectMode = if ($OutputMode -eq 'Single') { 'browse' } else { 'extended' }
        $tree = New-TtkTreeview $body -Columns $ids -Show headings -SelectMode $selectMode -Height 20 | Set-TkGrid 0 0 -Sticky nsew -PassThru
        Connect-TkScrollbar (New-TtkScrollbar $body | Set-TkGrid 0 1 -Sticky ns -PassThru) $tree
        Connect-TkScrollbar (New-TtkScrollbar $body -Orient horizontal | Set-TkGrid 1 0 -Sticky ew -PassThru) $tree
        $body.GridRowConfigure(0, @{ weight = 1 })
        $body.GridColumnConfigure(0, @{ weight = 1 })

        $update = {
            $selected = $tree.Selection()
            $found = $Table.Find($filter.Value, $state.Sort, $state.Descending)
            $null = $tree.Call('children', '', $found)
            if ($selected) {
                # Selection() only returns visible rows, but hidden rows would still be selected when they appear again.
                $remaining = $tree.Selection()
                $tree.SelectionRemove($selected)
                $tree.SelectionAdd($remaining)
            }
            $status['text'] = [PSTkUI.Messages]::Get('GridStatus', $found.Count, $Table.Count)
        }
        $filter.TraceAdd('write', $update)

        $textFont = Get-TkFont TkDefaultFont -Master $window
        $headingFont = Get-TkFont TkHeadingFont -Master $window
        $space = $textFont.Measure('00')
        $sortBy = {
            param([int]$Column)
            $state.Descending = $state.Sort -eq $Column -and -not $state.Descending
            $state.Sort = $Column
            for ($i = 0; $i -lt $Table.Columns.Count; $i++) {
                $mark = if ($i -ne $Column) { '' } elseif ($state.Descending) { " $([char]0x25BC)" } else { " $([char]0x25B2)" }
                $tree.Heading("c$i", @{ text = $Table.Columns[$i].Name + $mark })
            }
            & $update
            $null = $tree.Call('yview', 'moveto', 0)
        }
        for ($i = 0; $i -lt $Table.Columns.Count; $i++) {
            $column = $Table.Columns[$i]
            $anchor = if ($column.AlignRight) { 'e' } else { 'w' }
            $width = $space + [Math]::Max($headingFont.Measure("$($column.Name) $([char]0x25BC)"), $textFont.Measure($column.Widest))
            $tree.Heading("c$i", @{ text = $column.Name; anchor = $anchor; command = { & $sortBy $i }.GetNewClosure() })
            # The last column takes up the remaining space.
            $tree.Column("c$i", @{ anchor = $anchor; width = $width; minwidth = $space * 2; stretch = $i -eq $Table.Columns.Count - 1 })
        }

        $copy = {
            $rows = [int[]]$tree.Selection()
            if (-not $rows.Count) { return }
            $window.ClipboardClear()
            $window.ClipboardAppend($Table.ToClipboardText($rows, $state.Shown))
        }
        $selectAll = { $tree.SelectionSet($tree.Children()) }
        $visible = @(foreach ($id in $ids) { New-TkBooleanVar $true -Master $window })
        $chooseColumns = {
            $shown = @(for ($i = 0; $i -lt $visible.Count; $i++) { if ($visible[$i].Value) { $i } })
            # At least one column has to remain.
            if ($shown.Count) { $state.Shown = $shown } else { $visible[$state.Shown[0]].Value = $true }
            $tree.Configure(@{ displaycolumns = @($state.Shown | ForEach-Object { "c$_" }) })
        }
        $menu = New-TkMenu $window
        $menu.AddCommand(@{ label = [PSTkUI.Messages]::Get('GridCopy'); command = $copy })
        if ($OutputMode -ne 'Single') { $menu.AddCommand(@{ label = [PSTkUI.Messages]::Get('GridSelectAll'); command = $selectAll }) }
        $menu.AddSeparator()
        $columnMenu = New-TkMenu $menu
        for ($i = 0; $i -lt $visible.Count; $i++) {
            $columnMenu.AddCheckbutton(@{ label = $Table.Columns[$i].Name; variable = $visible[$i]; command = $chooseColumns })
        }
        $menu.AddCascade(@{ label = [PSTkUI.Messages]::Get('GridColumns'); menu = $columnMenu })
        $button = if ($window.App.Call('tk', 'windowingsystem') -eq 'aqua') { '<Button-2>' } else { '<Button-3>' }
        $tree.Bind($button, {
                $row = $tree.IdentifyRow($_.Y)
                if ($row -and $tree.Selection() -notcontains $row) { $tree.SelectionSet($row) }
                $menu.Popup($_.XRoot, $_.YRoot)
            })
        $tree.Bind('<<Copy>>', $copy)
        if ($OutputMode -ne 'Single') { $tree.Bind('<<SelectAll>>', $selectAll) }

        # The arrow keys only work in the table after a row has been selected.
        $enterTable = {
            if ($tree.Selection() -or -not $tree.Children()) { return }
            $row = $tree.Children()[0]
            $tree.FocusItem($row)
            $tree.SelectionSet($row)
            $tree.See($row)
        }
        $tree.Bind('<<TraverseIn>>', $enterTable)
        $search.Bind('<Down>', { $tree.Focus(); & $enterTable })

        if ($OutputMode -ne 'None') {
            $accept = {
                $state.Result = [int[]]$tree.Selection()
                if ($state.Result.Count) { $window.Destroy() }
            }
            New-TtkButton $bottom -Text ([PSTkUI.Messages]::Get('ButtonCancel')) -Command { $window.Destroy() } | Set-TkPack -Side right
            $ok = New-TtkButton $bottom -Text ([PSTkUI.Messages]::Get('ButtonOK')) -Command $accept -Default active -State disabled |
                Set-TkPack -Side right -PadX 6 -PassThru
            $tree.Bind('<<TreeviewSelect>>', { $null = $ok.State($(if ($tree.Selection()) { '!disabled' } else { 'disabled' })) })
            if ($OutputMode -eq 'Single') { $tree.Bind('<Double-1>', { if ($tree.IdentifyRegion($_.X, $_.Y) -eq 'cell') { & $accept } }) }
            $window.Bind('<Return>', $accept)
            $window.Bind('<Escape>', { $window.Destroy() })
        }

        # Inserting all rows with one call is much faster than calling Insert() for each.
        $null = $window.App.Call('apply', '{tree rows} {foreach {id values} $rows {$tree insert {} end -id $id -values $values}}', $tree, $Table.ToList())
        & $update

        # With many columns, the table asks for more space than the screen has.
        $window.UpdateIdleTasks()
        $width = [Math]::Min([Math]::Max($body.WinfoReqWidth(), $space * 40), [int]($window.WinfoScreenWidth() * 0.8))
        $height = [Math]::Min($body.WinfoReqHeight(), [int]($window.WinfoScreenHeight() * 0.7))
        $body.GridPropagate($false)
        $body.Configure(@{ width = $width; height = $height })
        if ($Ready) { $window.Bind('<Map>', { $null = $Ready.Set() }) }
        Wait-DialogWindow $window $Owner $search
        $state.Result
    }
}

$script:GridWindow = New-Object System.Collections.ArrayList

# Shows a table without waiting. The window runs on its own thread, because only an event loop keeps it alive.
function Start-GridWindow([PSTkUI.GridTable]$Table, [string]$Title) {
    foreach ($shell in $script:GridWindow.ToArray()) { if ($shell.InvocationStateInfo.State -ne 'Running') { Stop-GridWindow $shell } }

    $runspace = [runspacefactory]::CreateRunspace($Host)
    if ($script:OnWindows) { $runspace.ApartmentState = 'STA' }
    $runspace.ThreadOptions = 'ReuseThread'
    $runspace.Open()
    $shell = [powershell]::Create()
    $shell.Runspace = $runspace
    $null = $script:GridWindow.Add($shell)
    $ready = New-Object Threading.ManualResetEvent $false
    $null = $shell.AddScript({
            param($Module, $Culture, $UICulture, $Table, $Title, $Ready)
            [Threading.Thread]::CurrentThread.CurrentCulture = $Culture
            [Threading.Thread]::CurrentThread.CurrentUICulture = $UICulture
            # Without try, PowerShell would only write errors to a stream and continue.
            try { & (Import-Module $Module -PassThru) { Show-GridWindow $args[0] $args[1] 'None' $null $args[2] } $Table $Title $Ready }
            catch { throw }
        }).AddParameters(@(
            (Join-Path $MyInvocation.MyCommand.Module.ModuleBase 'PSTkUI.psd1')
            [cultureinfo]::CurrentCulture, [cultureinfo]::CurrentUICulture, $Table, $Title, $ready
        ))
    $running = $shell.BeginInvoke()
    # Return once the window is visible, or report why it could not be shown.
    while (-not $ready.WaitOne(20)) {
        if (-not $running.IsCompleted) { continue }
        try { $null = $shell.EndInvoke($running) }
        finally { Stop-GridWindow $shell }
        break
    }
}

function Stop-GridWindow([powershell]$Shell) {
    $script:GridWindow.Remove($Shell)
    $Shell.Stop()
    $Shell.Runspace.Dispose()
    $Shell.Dispose()
}
