# Widgets, layout, events, images, fonts and styles
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

$moduleRoot = Join-Path $PSScriptRoot '..\PSTkUI'
$constructors = Get-Command -Module PSTkUI -Name New-Tk*, New-Ttk* |
    Where-Object { $_.Name -notin 'New-Tk', 'New-TkPhotoImage', 'New-TkFont' -and $_.Name -notlike '*Var' }

Test-Case 'All widgets can be created' {
    $root = New-Tk
    Assert-Equal @($constructors).Count 36
    foreach ($command in $constructors) {
        $widget = & $command $root
        Assert-True $widget.WinfoExists() $command.Name
        $expected = $command.OutputType[0].Name
        Assert-Equal $widget.GetType().FullName $expected
    }
}

Test-Case 'The parameter lists match the bundled Tk' {
    $root = New-Tk
    $data = & (Join-Path $moduleRoot 'Data\WidgetOption.ps1')
    # The list comes from the runtime for Windows. All patch levels of 8.6 have the same options.
    if ($onWindows) { Assert-Equal $data.TkVersion $root.App.PatchLevel }
    foreach ($type in $data.Option.Keys) {
        $widget = [PSTkUI.TkWidget]::Create($root, $type, $null, @{})
        $actual = @($widget.Configure().Keys) | Sort-Object
        Assert-Equal ($data.Option[$type].ToLowerInvariant().Split(' ') | Sort-Object) $actual
    }
}

Test-Case 'Options: parameters, aliases, -Option, Configure and indexers' {
    $root = New-Tk
    $label = New-TkLabel $root -bg red -Text 'A' -Option @{ '-Relief' = 'solid'; PadX = 5 }
    Assert-Equal @($label['background'], $label['Text'], $label.Cget('-relief'), $label['padx']) @('red', 'A', 'solid', 5)
    $label.Configure(@{ Text = 'B' })
    $label['fg'] = 'blue'
    Assert-Equal @($label['text'], $label['foreground']) @('B', 'blue')
    Assert-Equal $label.Configure()['text'] 'B'
}

Test-Case 'Common parameters are not passed to Tk' {
    $root = New-Tk
    $label = New-TkLabel $root -Text 'x' -ErrorAction Stop -Verbose:$false
    Assert-Equal $label['text'] 'x'
}

Test-Case 'Master defaults to the first root window' {
    $root = New-Tk
    Assert-Equal (New-TkLabel).Master.Path '.'
    $root.Destroy()
    Assert-Throws { New-TkLabel } 'Create a window with New-Tk first'
}

Test-Case 'Layout: pack, grid and place' {
    $root = New-Tk
    $a = New-TkLabel $root | Set-TkPack -Side left -Fill both -Expand -PadX @(3, 4) -PassThru
    $info = $a.PackInfo()
    Assert-Equal @($info.side, $info.fill, $info.expand, $info.padx) @('left', 'both', 1, '3 4')
    Assert-Equal @(New-TkLabel $root | Set-TkPack).Count 0

    $frame = New-TkFrame $root
    $b = New-TkLabel $frame | Set-TkGrid 2 1 -ColumnSpan 2 -Sticky ew -PassThru
    $info = $b.GridInfo()
    Assert-Equal @($info.row, $info.column, $info.columnspan, $info.sticky) @(2, 1, 2, 'ew')
    $frame.GridColumnConfigure(1, @{ weight = 3 })
    Assert-Equal $root.App.Call('grid', 'columnconfigure', $frame, 1, '-weight') 3

    $c = New-TkLabel $frame | Set-TkPlace -RelX 0.5 -Y 10 -Anchor center -PassThru
    $info = $c.PlaceInfo()
    Assert-Equal @($info.relx, $info.y, $info.anchor) @('0.5', 10, 'center')
    $c.PlaceForget()
    Assert-Equal $c.PlaceInfo().Count 0
}

Test-Case 'Event information and suppressing the default behavior' {
    $root = New-Tk
    $seen = @{ Second = 0 }
    $canvas = New-TkCanvas $root -Width 200 -Height 100
    $canvas.Pack()
    $root.Update()
    $canvas.Bind('<Button-1>', { param($e) $seen.Same = $e -eq $_; $seen.Event = $_; $seen.This = $this })
    $canvas.EventGenerate('<Button-1>', @{ x = 12; y = 34 })
    Assert-Equal @($seen.Event.Type, $seen.Event.X, $seen.Event.Y, $seen.Event.Num, $seen.Same) @('ButtonPress', 12, 34, 1, $true)
    Assert-Equal @($seen.Event.Widget.Path, $seen.This.Path) @($canvas.Path, $canvas.Path)

    $canvas.Bind('<Button-3>', { 'break' })
    $canvas.Bind('<Button-3>', { $seen.Second++ }, $true)
    $canvas.EventGenerate('<Button-3>')
    Assert-Equal $seen.Second 0
    $canvas.Bind('<Button-3>', { break })
    $canvas.Bind('<Button-3>', { $seen.Second++ }, $true)
    $canvas.EventGenerate('<Button-3>')
    Assert-Equal $seen.Second 0
    $canvas.Bind('<Button-3>', { 'other' })
    $canvas.Bind('<Button-3>', { $seen.Second++ }, $true)
    $canvas.EventGenerate('<Button-3>')
    Assert-Equal $seen.Second 1
    $canvas.Bind('<<Custom>>', { $seen.Detail = $_.Detail; $seen.Type = $_.Type })
    $canvas.EventGenerate('<<Custom>>', @{ data = '日本語 データ' })
    Assert-Equal @($seen.Type, $seen.Detail) @('VirtualEvent', '日本語 データ')
}

Test-Case 'Modifier keys' {
    $root = New-Tk
    $seen = @{}
    $root.Bind('<Button-1>', { $seen.Event = $_ })
    $root.Update()
    $root.EventGenerate('<Button-1>', @{ state = 5 })
    Assert-Equal @($seen.Event.Shift, $seen.Event.Control, $seen.Event.Alt) @($true, $true, $false)
}

Test-Case 'Input validation' {
    $root = New-Tk
    $seen = @{}
    foreach ($command in 'New-TkEntry', 'New-TtkEntry') {
        $entry = & $command $root -Validate key -ValidateCommand { $seen.Info = $_; $_.NewValue -match '^\d*$' }
        $entry.Insert(0, '12')
        $entry.Insert('end', 'x')
        Assert-Equal $entry.Get() '12'
        Assert-Equal @($seen.Info.Action, $seen.Info.Text, $seen.Info.OldValue, $seen.Info.NewValue, $seen.Info.Index) @('insert', 'x', '12', '12x', 2)
    }
}

Test-Case 'Entry, Spinbox and Combobox' {
    $root = New-Tk
    $entry = New-TtkEntry $root
    $entry.Set('hello')
    $entry.Delete(0, 2)
    Assert-Equal $entry.Get() 'llo'
    $entry.SelectAll()
    Assert-True $entry.SelectionPresent()
    foreach ($command in 'New-TkSpinbox', 'New-TtkSpinbox') {
        $spin = & $command $root -From 0 -To 9
        $spin.Set(4)
        Assert-Equal $spin.Get() 4
    }
    $combo = New-TtkCombobox $root -Values @('赤 色', '青', '緑')
    $combo.Current(1)
    Assert-Equal @($combo.Get(), $combo.Current()) @('青', 1)
    Assert-Equal $combo.Values() @('赤 色', '青', '緑')
    $combo.Set('他')
    Assert-Equal $combo.Current() -1
}

Test-Case 'Text' {
    $root = New-Tk
    $text = New-TkText $root -Undo $true
    $text.Insert('end', "一行目`n二行目")
    Assert-Equal $text.Get(2.0, 'end-1c') '二行目'
    Assert-Equal $text.Get(1.0, '1.2') '一行'
    Assert-Throws { $text.Get(1.5) } 'must be quoted'
    Assert-Equal $text.Search('二', '1.0') '2.0'
    Assert-True ($null -eq $text.Search('無', '1.0'))
    $text.TagAdd('mark', '1.0', '1.1')
    $text.TagConfigure('mark', @{ foreground = 'red' })
    Assert-Equal $text.TagRanges('mark') @('1.0', '1.1')
    $text.Insert('end', '追加', 'mark', 'other')
    Assert-Equal $text.TagRanges('other').Count 2
    $text.Set('新')
    Assert-Equal $text.Get() '新'
    $text.EditModified($false)
    Assert-Equal $text.EditModified() $false
    $text.Clear()
    Assert-Equal $text.Get() ''
}

Test-Case 'Listbox' {
    $root = New-Tk
    $list = New-TkListbox $root -SelectMode extended
    $list.Insert('end', 'a', 'b')
    $list.Insert('end', [string[]]('c', 'd e'))
    Assert-Equal $list.Size() 4
    Assert-Equal $list.Get(0, 'end') @('a', 'b', 'c', 'd e')
    $list.SelectionSet(1, 2)
    Assert-Equal $list.CurSelection() @(1, 2)
    $list.Delete(0)
    Assert-Equal $list.Get(0) 'b'
}

Test-Case 'Canvas' {
    $root = New-Tk
    $canvas = New-TkCanvas $root
    $line = $canvas.CreateLine(0, 0, 10, 20, @{ fill = 'red'; tags = @('t1', 't2') })
    $shape = $canvas.CreatePolygon(@(0, 0, 10, 0, 10, 10), @{ fill = 'blue' })
    Assert-Equal @($canvas.Type($line), $canvas.Type($shape)) @('line', 'polygon')
    Assert-Equal $canvas.GetTags($line) @('t1', 't2')
    $canvas.Move($line, 5, 5)
    Assert-Equal $canvas.Coords($line) @(5, 5, 15, 25)
    $canvas.Coords($line, 1, 2, 3, 4)
    Assert-Equal $canvas.Coords($line) @(1, 2, 3, 4)
    $canvas.ItemConfigure($line, @{ fill = 'green' })
    Assert-Equal $canvas.ItemCget($line, 'fill') 'green'
    Assert-Equal $canvas.FindAll() @($line, $shape)
    $canvas.Delete('all')
    Assert-Equal @($canvas.FindAll()).Count 0
}

Test-Case 'Treeview' {
    $root = New-Tk
    $tree = New-TtkTreeview $root -Columns @('c1', 'c2')
    $tree.Heading('c1', @{ text = '見出し' })
    Assert-Equal $tree.Heading('c1', 'text') '見出し'
    $a = $tree.Insert('', 'end', @{ text = '親'; values = @('x y', '007') })
    $b = $tree.Insert($a, 'end', @{ text = '子' })
    Assert-Equal $tree.Values($a) @('x y', '007')
    Assert-Equal $tree.Item($a).text '親'
    Assert-Equal $tree.ParentOf($b) $a
    Assert-Equal $tree.Children($a) @($b)
    Assert-Equal $tree.Insert('', 'end', @{ values = 1; text = 'x'; tags = 't'; id = 'my-id'; open = $true }) 'my-id'
    $tree.Delete('my-id')
    $tree.Set($a, 'c1', '変更')
    Assert-Equal $tree.Set($a, 'c1') '変更'
    $tree.SelectionSet($a, $b)
    Assert-Equal $tree.Selection() @($a, $b)
    $tree.Item($a, @{ open = $true })
    Assert-Equal $tree.Item($a, 'open') 1
    $tree.Delete($tree.Children())
    Assert-Equal @($tree.Children()).Count 0
    $height = [int]$root.App.Call('ttk::style', 'lookup', 'Treeview', '-rowheight')
    Assert-True ($height -gt [int](Get-TkFont).Metrics().linespace) 'rows are lower than the text'
}

Test-Case 'Notebook, PanedWindow, Progressbar and Scale' {
    $root = New-Tk
    $book = New-TtkNotebook $root
    $first = New-TtkFrame $book
    $second = New-TtkFrame $book
    $book.Add($first, @{ text = '一' })
    $book.Add($second, @{ text = '二' })
    $book.Select($second)
    Assert-Equal @($book.Select().Path, $book.Index('current'), $book.Tab($first, 'text'), $book.Tabs().Count) @($second.Path, 1, '一', 2)
    $pane = New-TtkPanedWindow $root -Orient horizontal
    $pane.Add((New-TtkFrame $pane), @{ weight = 1 })
    Assert-Equal @($pane.Panes()).Count 1
    $bar = New-TtkProgressbar $root -Maximum 50
    $bar.Step(10)
    Assert-Equal ([double]$bar['value']) 10
    $scale = New-TtkScale $root -From 0 -To 1
    $scale.Set(0.5)
    Assert-Equal $scale.Get() 0.5
}

Test-Case 'Menu' {
    $root = New-Tk
    $seen = @{}
    $menu = New-TkMenu $root
    $file = New-TkMenu $menu
    $menu.AddCascade(@{ label = 'ファイル'; menu = $file })
    $file.AddCommand(@{ label = '開く'; command = { $seen.Open = $true } })
    $file.AddSeparator()
    $flag = New-TkBooleanVar $false
    $file.AddCheckbutton(@{ label = '表示'; variable = $flag })
    $root.Configure(@{ menu = $menu })
    $null = $file.Invoke(0)
    $null = $file.Invoke('表示')
    Assert-Equal @($seen.Open, $flag.Value, $file.Index('end'), $file['tearoff']) @($true, $true, 2, 0)
    $file.EntryConfigure(0, @{ state = 'disabled' })
    Assert-Equal $file.EntryCget(0, 'state') 'disabled'
}

Test-Case 'ttk states' {
    $root = New-Tk
    $button = New-TtkButton $root
    $null = $button.State('disabled')
    Assert-True $button.InState('disabled')
    $null = $button.State('!disabled')
    Assert-Equal $button.InState('disabled') $false
}

Test-Case 'Center uses the size of the window' {
    # Distance between the center of a window and a point. Title bars and borders are not taken into account, so allow a little.
    function Assert-Center($Window, [double]$X, [double]$Y) {
        $isCentered = {
            [Math]::Abs($Window.WinfoRootX() + $Window.WinfoWidth() / 2 - $X) -le 60 -and [Math]::Abs($Window.WinfoRootY() + $Window.WinfoHeight() / 2 - $Y) -le 60
        }
        # On Linux, the window manager has the last word. The one of WSL sometimes ignores the position of a new window.
        for ($i = 0; $i -lt 3 -and -not $onWindows -and -not (Wait-Condition $Window $isCentered 1); $i++) { $Window.Center() }
        Assert-True (Wait-Condition $Window $isCentered) "$($Window.Geometry()) with its content at $($Window.WinfoRootX()), $($Window.WinfoRootY()) is not centered on $X, $Y"
    }
    $root = New-Tk
    New-TtkLabel $root -Text 'x' | Set-TkPack
    $middle = ($root.WinfoScreenWidth() / 2), ($root.WinfoScreenHeight() / 2)
    $root.Center()
    Assert-Center $root @middle
    # Before and after the window has appeared, and after moving it
    foreach ($geometry in '500x300', '400x350', '300x200+10+20') {
        $root.Geometry($geometry)
        $root.Center()
        Assert-Center $root @middle
        Assert-True (Wait-Condition $root { $root.Geometry() -like "$($geometry.Split('+')[0])+*" }) $root.Geometry()
    }
    $root.Destroy()

    $root = New-Tk -Geometry '520x360'
    $root.MaxSize(600, 400)
    $root.Center()
    Assert-Center $root @middle
    Assert-Equal $root.App.Call('wm', 'maxsize', $root) '600 400'

    # A dialog is centered on its parent, but stays on the desktop.
    $dialog = New-TkToplevel $root
    $dialog.Geometry('300x200')
    $dialog.Center()
    Assert-Center $dialog ($root.WinfoRootX() + $root.WinfoWidth() / 2) ($root.WinfoRootY() + $root.WinfoHeight() / 2)
    $root.Geometry('+0+0')
    $root.Update()
    $dialog.Geometry('580x700')
    $dialog.Center()
    Assert-True (Wait-Condition $dialog { $dialog.WinfoRootY() -ge 0 }) $dialog.Geometry()
    # If the parent is outside the desktop, use the screen. Linux may not allow such a position.
    if ($onWindows) {
        $root.Geometry('+-5000+-5000')
        $root.Update()
        $dialog.Center()
        Assert-Center $dialog @middle
    }

    # Without a size, the window follows its content again.
    $dialog.Withdraw()
    $dialog.Geometry('')
    New-TkFrame $dialog -Width 240 -Height 160 | Set-TkPack
    $dialog.Center()
    $null = Wait-Condition $dialog { $dialog.WinfoWidth() -eq 240 }
    Assert-Equal @($dialog.WinfoWidth(), $dialog.WinfoHeight()) @(240, 160)
}

Test-Case 'Window operations' {
    $root = New-Tk '題名' -Geometry '320x240+40+50'
    $root.Update()
    Assert-Equal @($root.Title(), $root.WinfoWidth(), $root.WinfoHeight()) @('題名', 320, 240)
    $root.Attributes('topmost', $true)
    # On Linux, the window manager decides whether to follow this request.
    if ($onWindows) { Assert-Equal $root.Attributes('topmost') 1 }
    $root.Withdraw()
    Assert-Equal $root.State() 'withdrawn'
    $seen = @{}
    $window = New-TkToplevel $root
    $window.Title('子')
    $window.Protocol('WM_DELETE_WINDOW', { $seen.Closed = $true; $window.Destroy() })
    $null = $root.Eval([string]$window.App.Call('wm', 'protocol', $window, 'WM_DELETE_WINDOW'))
    Assert-Equal @($seen.Closed, $window.WinfoExists()) @($true, $false)
}

Test-Case 'Connecting a scrollbar' {
    $root = New-Tk
    $list = New-TkListbox $root -Height 5
    $bar = New-TtkScrollbar $root -Orient vertical
    Connect-TkScrollbar $bar $list
    $list.Insert('end', 1..100)
    $list.Pack()
    $bar.Pack()
    $root.Update()
    Assert-True ($bar.Get()[1] -lt 0.2) 'the thumb size was not updated'
    $list.See('end')
    $root.Update()
    Assert-Equal $bar.Get()[1] 1
}

Test-Case 'Images: file, bytes and Base64' {
    $root = New-Tk
    $base64 = 'iVBORw0KGgoAAAANSUhEUgAAAAIAAAADCAYAAAC56t6BAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg=='
    $image = New-TkPhotoImage -Width 4 -Height 3
    $image.Put('red', 0, 0, 4, 3)
    $folder = Join-Path ([IO.Path]::GetTempPath()) "pstkui 画像 $PID"
    $null = New-Item -ItemType Directory -Path $folder
    try {
        Push-Location $folder
        $image.Write((Join-Path $folder '図.png'), 'png')
        $loaded = New-TkPhotoImage '.\図.png'
        Assert-Equal @($loaded.Width(), $loaded.Height()) @(4, 3)
        $bytes = [IO.File]::ReadAllBytes((Join-Path $folder '図.png'))
        Assert-Equal (New-TkPhotoImage -Data $bytes).Width() 4
        Assert-Equal (New-TkPhotoImage -Data ([Convert]::ToBase64String($bytes))).Height() 3
    }
    finally {
        Pop-Location
        Remove-Item -LiteralPath $folder -Recurse
    }
    Assert-Equal $image.Zoom(2).Width() 8
    $label = New-TkLabel $root -Image $image
    Assert-Equal $label['image'] $image.Name
    $root.IconPhoto($image)
    Assert-Throws { New-TkPhotoImage '.\nothing.png' } 'nothing.png'
}

Test-Case 'Fonts' {
    $root = New-Tk
    $font = New-TkFont 'Meiryo UI' 12 -Weight bold
    Assert-Equal @($font.Cget('family'), $font.Cget('size'), $font.Cget('weight')) @('Meiryo UI', 12, 'bold')
    $before = $font.Measure('Width')
    $font.Configure(@{ size = 24 })
    Assert-True ($font.Measure('Width') -gt $before)
    $label = New-TkLabel $root -Font @('Yu Gothic UI', 14, 'bold')
    Assert-Equal $label['font'] '{Yu Gothic UI} 14 bold'
    Assert-True (@(Get-TkFont -ListFamily).Count -gt 1)
    Assert-Throws { Get-TkFont 'NoSuchFont' } 'Named font not found: NoSuchFont'
}

Test-Case 'Styles and themes' {
    $root = New-Tk
    Assert-True ((Get-TtkTheme -ListAvailable) -contains 'clam')
    Set-TtkTheme clam
    Assert-Equal (Get-TtkTheme) 'clam'
    Set-TtkStyle 'Big.TButton' -Option @{ font = @('Meiryo UI', 14) } -Map @{ background = @('pressed', 'navy', 'active', 'skyblue') }
    Assert-Equal $root.App.Call('ttk::style', 'lookup', 'Big.TButton', '-font') '{Meiryo UI} 14'
    Assert-Equal $root.App.Call('ttk::style', 'lookup', 'Big.TButton', '-background', 'active') 'skyblue'
    $null = New-TtkButton $root -Style 'Big.TButton'
    Assert-Throws { Set-TtkTheme nothing } 'nothing'
}

Test-Case 'Clipboard methods exist' {
    # Only check that they exist, to leave the clipboard of the user alone.
    $root = New-Tk
    foreach ($name in 'ClipboardGet', 'ClipboardClear', 'ClipboardAppend') { Assert-True ($root.PSObject.Methods.Name -contains $name) }
}

Complete-Test
