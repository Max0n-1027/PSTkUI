# PSTkUI guide

[日本語](guide.ja.md) | [Back to the README](../README.md)

This guide explains how to build GUIs with PSTkUI, starting with your first window. You do not need to know Tk or tkinter.

**About the examples**: Examples that contain `New-Tk` run as they are. The others are excerpts and assume that `$root` contains a window.

- [Setup](#setup)
- Basics: [1. Your first window](#1-your-first-window) / [2. Widgets](#2-widgets) / [3. Layout](#3-layout) / [4. Variables](#4-variables) / [5. Responding to the user](#5-responding-to-the-user)
- Building blocks: [6. Individual widgets](#6-individual-widgets) / [7. Menus](#7-menus) / [8. Dialogs](#8-dialogs) / [9. Windows](#9-windows) / [10. Appearance](#10-appearance)
- Beyond the basics: [11. Long operations](#11-long-operations) / [12. Building tools](#12-building-tools)
- [Troubleshooting](#troubleshooting) / [Learning more](#learning-more)

## Setup

After installing the module as described in the [README](../README.md#installation), this line is all you need.

```powershell
Import-Module PSTkUI
```

To use the module without installing it, give the location of the `PSTkUI` folder, as in `Import-Module C:\Tools\PSTkUI`. The examples below omit this line.

> **On Windows PowerShell 5.1**: Save scripts that contain characters such as `é` or `日` as "UTF-8 with BOM". Without the BOM, these characters are garbled.

## 1. Your first window

```powershell
$root = New-Tk -Title 'Greeting'
$name = New-TkStringVar 'PowerShell'

New-TtkLabel $root -Text 'Name' | Set-TkPack -PadX 24 -PadY @(16, 4)
$entry = New-TtkEntry $root -TextVariable $name -Width 28 | Set-TkPack -PadX 24 -PassThru
New-TtkButton $root -Text 'Say hello' -Command {
    Show-TkMessageBox "Hello, $($name.Value)!"
} | Set-TkPack -PadY 16

$entry.Focus()
Start-TkMainLoop $root
```

![A window with a field for the name and a button](images/en/hello.png)

Every script consists of these four steps.

1. **Create a window** with `New-Tk`.
2. **Create widgets**, the parts of the window, with functions such as `New-TtkLabel`. The first argument is the parent that contains the widget.
3. **Arrange them** with functions such as `Set-TkPack`. Widgets are invisible until you arrange them.
4. **Show the window and wait for input** with `Start-TkMainLoop`. The script only continues after the window is closed.

To use a widget later, add `-PassThru` to the function that arranges it and store the result in a variable, like `$entry` above.

## 2. Widgets

### Types

| Purpose | Function | Reading and writing the value |
|---|---|---|
| Show text or an image | `New-TtkLabel` | `['text']` |
| Button | `New-TtkButton` | |
| One line of input | `New-TtkEntry` | `.Get()`, `.Set()` |
| Choose from a list | `New-TtkCombobox` | `.Get()`, `.Set()` |
| Increase or decrease a number | `New-TtkSpinbox` | `.Get()`, `.Set()` |
| Turn something on or off | `New-TtkCheckbutton` | Variable given to `-Variable` |
| Choose exactly one option | `New-TtkRadiobutton` | Variable given to `-Variable` |
| Choose a value with a slider | `New-TtkScale` | `.Get()`, `.Set()` |
| Multiple lines of text | `New-TkText` | `.Get()`, `.Set()` |
| List | `New-TkListbox` | `.Get()`, `.CurSelection()` |
| Table or tree | `New-TtkTreeview` | `.Values()`, `.Selection()` |
| Drawings | `New-TkCanvas` | |
| Progress | `New-TtkProgressbar` | Variable given to `-Variable` |
| Group widgets | `New-TtkFrame`, `New-TtkLabelFrame` | |
| Tabs, resizable panes | `New-TtkNotebook`, `New-TtkPanedWindow` | |

Some widgets exist twice, such as `New-TtkButton` and `New-TkButton`. Normally, use the one starting with `New-Ttk`, which matches the look of the operating system. The one starting with `New-Tk` lets you freely change colors and more for each widget.

### Changing options

Set options with parameters when you create a widget. To change them later, use `[ ]` or `Configure()`.

```powershell
$label = New-TtkLabel $root -Text 'Working' | Set-TkPack -PassThru

$label['text'] = 'Done'                                     # Change one option
$label.Configure(@{ text = 'Done'; foreground = 'green' })  # Change several options
$label['text']                                              # Read an option (always a string)
```

To see the available options, type `New-TtkLabel $root -` and press the Tab key repeatedly.

### Enabling and disabling

```powershell
$save = New-TtkButton $root -Text 'Save' -State disabled | Set-TkPack -PassThru
$null = $save.State('!disabled')   # Enable
$null = $save.State('disabled')    # Disable
$save.InState('disabled')          # True if disabled
```

`State()` is for widgets starting with `New-Ttk`. For others, such as `New-TkText`, use `$text['state'] = 'disabled'` and `'normal'`. While a Text widget is disabled, scripts cannot write to it either.

### Hiding and removing

```powershell
$note = New-TtkLabel $root -Text 'Note' | Set-TkPack -PassThru
$note.PackForget()   # Hide. Arrange it with Set-TkPack again to show it
$note.Destroy()      # Remove. This cannot be undone
```

Hide widgets arranged with `Set-TkGrid` using `GridRemove()`. Calling `Grid()` brings them back to the same position.

## 3. Layout

| Function | Best for |
|---|---|
| `Set-TkPack` | Placing widgets one after another, vertically or horizontally: toolbars and the overall structure of a window |
| `Set-TkGrid` | Aligning widgets in rows and columns: input forms |
| `Set-TkPlace` | Positions given as coordinates or proportions, for example to overlap widgets |

**Mixing `Set-TkPack` and `Set-TkGrid` in the same parent causes an error.** To use both, separate them with `New-TtkFrame`.

### An input form (grid)

```powershell
$root = New-Tk -Title 'Connection'
$form = New-TtkFrame $root -Padding 16 | Set-TkPack -Fill both -Expand -PassThru
$form.GridColumnConfigure(1, @{ weight = 1 })   # Let column 1 grow horizontally

New-TtkLabel $form -Text 'Server' | Set-TkGrid 0 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkEntry $form -Width 30 | Set-TkGrid 0 1 -Sticky ew -PadY 4
New-TtkLabel $form -Text 'Port' | Set-TkGrid 1 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkSpinbox $form -From 1 -To 65535 | Set-TkGrid 1 1 -Sticky ew -PadY 4

# Put the buttons in their own frame and arrange them there with pack
$buttons = New-TtkFrame $form | Set-TkGrid 2 0 -ColumnSpan 2 -Sticky e -PadY @(12, 0) -PassThru
New-TtkButton $buttons -Text 'Connect' | Set-TkPack -Side left -PadX 8
New-TtkButton $buttons -Text 'Close' -Command { $root.Destroy() } | Set-TkPack -Side left

Start-TkMainLoop $root
```

![A form with fields for the server and the port](images/en/form.png)

- `Set-TkGrid 0 1` means row 0, column 1. Numbers start at 0.
- `-Sticky` is the side of the cell that the widget sticks to: `w` for left, `e` for right. `ew` fills the width, and `nsew` fills the whole cell.
- With a `weight` of 1 or more in `GridColumnConfigure` and `GridRowConfigure`, the column or row grows with the window.
- `-PadX @(0, 12)` adds a margin of 0 on the left and 12 on the right. `-PadX 12` adds 12 on both sides.

### The structure of a window (pack)

```powershell
$root = New-Tk -Title 'Notes' -Geometry '520x320'

$toolbar = New-TtkFrame $root -Padding 6 | Set-TkPack -Side top -Fill x -PassThru
New-TtkButton $toolbar -Text 'Clear' -Command { $text.Clear() } | Set-TkPack -Side left
New-TtkLabel $root -Text 'Ready' -Padding 6 | Set-TkPack -Side bottom -Fill x

$scroll = New-TtkScrollbar $root | Set-TkPack -Side right -Fill y -PassThru
$text = New-TkText $root | Set-TkPack -Side left -Fill both -Expand -PassThru
Connect-TkScrollbar $scroll $text

Start-TkMainLoop $root
```

- `-Side` is the side to attach to, and `-Fill` is the direction to fill. A widget with `-Expand` uses the remaining space.
- **Widgets take up space in the order you arrange them.** Start with toolbars, status bars and scrollbars, and end with the widget that fills the rest. Otherwise, scrollbars and the like disappear when the window gets smaller.
- For a horizontal scrollbar, use `New-TtkScrollbar $root -Orient horizontal`. A Text widget also needs `-Wrap none`.

### Sizes

- Without `-Geometry`, the window adapts to its content.
- Numbers are in pixels. For Entry, Label, Button and Text, `-Width` is a number of characters. For Text and Listbox, `-Height` is a number of lines.
- Margins given in points, as in `-PadX '12p'`, follow the scaling of the display.

## 4. Variables

When you link a variable to a widget, the variable always has the value shown in the window, and vice versa.

```powershell
$root = New-Tk -Title 'Order'
$count = New-TkIntVar 1
$gift = New-TkBooleanVar $false
$size = New-TkStringVar 'M'
$total = New-TkStringVar

$update = { $total.Value = "Total: $($count.Value * 500 + $(if ($gift.Value) { 200 } else { 0 })) yen" }
foreach ($variable in $count, $gift) { $variable.TraceAdd('write', $update) }

New-TtkScale $root -From 1 -To 10 -Variable $count -Length 240 | Set-TkPack -PadX 24 -PadY @(16, 4)
New-TtkLabel $root -TextVariable $count | Set-TkPack
New-TtkCheckbutton $root -Text 'Gift wrap (200 yen)' -Variable $gift | Set-TkPack -PadY 8
foreach ($item in 'S', 'M', 'L') {
    New-TtkRadiobutton $root -Text $item -Value $item -Variable $size | Set-TkPack
}
New-TtkLabel $root -TextVariable $total | Set-TkPack -PadY @(8, 16)

& $update
Start-TkMainLoop $root
"Count: $($count.Value), size: $($size.Value)"
```

| Function | Type of `.Value` |
|---|---|
| `New-TkStringVar` | String |
| `New-TkIntVar` | Integer |
| `New-TkDoubleVar` | Floating-point number |
| `New-TkBooleanVar` | `$true` or `$false` |

- Use `-TextVariable` for input fields and widgets that show text, and `-Variable` for checkboxes, sliders and so on.
- With `TraceAdd('write', { ... })`, you can run code whenever the value changes.
- You can still read the value after the window is closed.
- If you link a numeric variable to an input field, `.Value` is `$null` while the field contains something other than a number. It is safer to use `New-TkStringVar` for input fields and check the value yourself.

## 5. Responding to the user

### When a button is pressed

Pass a script block to `-Command`. Inside it, `$this` is the widget that was pressed.

```powershell
New-TtkButton $root -Text 'Only once' -Command { $this.State('disabled') } | Set-TkPack
```

### Keyboard and mouse

Pass the name of an event and a script block to `Bind()`. `$_` describes the event.

```powershell
$root.Bind('<Control-s>', { Write-Host 'Save' })
$root.Bind('<Motion>', { $root.Title("X=$($_.X) Y=$($_.Y)") })
$root.Bind('<Key>', { Write-Host "Key: $($_.KeySym)" })
```

| Event | Occurs when |
|---|---|
| `<Button-1>`, `<Double-Button-1>` | Left click, double click |
| `<Button-3>` | Right click (`<Button-2>` on macOS) |
| `<B1-Motion>`, `<ButtonRelease-1>` | Moving with the left button held down, releasing it |
| `<MouseWheel>` | Turning the wheel (`<Button-4>` and `<Button-5>` on Linux) |
| `<Return>`, `<Escape>`, `<F5>` | Pressing the key |
| `<Control-s>`, `<Control-S>` | Ctrl+S, Ctrl+Shift+S |
| `<KeyRelease>` | Releasing a key. Use this to examine the text after an edit |
| `<FocusIn>`, `<FocusOut>` | Entering or leaving an input field |
| `<Configure>` | The size or position changes |
| `<<ComboboxSelected>>` | Choosing an item of a Combobox |
| `<<ListboxSelect>>`, `<<TreeviewSelect>>` | The selection changes |
| `<<NotebookTabChanged>>` | Switching tabs |

The properties of `$_` include `X` and `Y` (position within the widget), `XRoot` and `YRoot` (position on the screen), `KeySym` (name of the key), `Char` (the character entered), `Delta` (movement of the wheel), `Control`, `Shift`, `Alt` and `Widget`.

`Bind` on a window responds to input in all widgets inside the window.

To prevent the default behavior of a widget, return `'break'` at the end. In the following example, the Enter key does not start a new line.

```powershell
$message = New-TkText $root -Height 3 | Set-TkPack -PassThru
$message.Bind('<Return>', { Write-Host "Sent: $($message.Get())"; $message.Clear(); 'break' })
```

### Restricting input

When `-ValidateCommand` returns `$false`, the edit is rejected. `$_.NewValue` is the content that the field would have if the edit were accepted.

```powershell
New-TtkEntry $root -Validate key -ValidateCommand { $_.NewValue -match '^\d{0,4}$' } | Set-TkPack
```

### Things to know about variables

Script blocks can read outer variables, but **assignments do not reach the outside**. To keep a value, use one of the following.

```powershell
$clicks = New-TkIntVar 0      # For values that are also shown in the window
$state = @{ Clicks = 0 }      # For values that are not shown
$script:clicksTotal = 0       # For values used throughout the script

New-TtkButton $root -Text 'Count' -Command {
    $clicks.Value++
    $state.Clicks++
    $script:clicksTotal++
} | Set-TkPack
```

Add `.GetNewClosure()` to script blocks created in a loop. Without it, every button uses the last value.

```powershell
foreach ($color in 'red', 'green', 'blue') {
    New-TtkButton $root -Text $color -Command { Write-Host $color }.GetNewClosure() | Set-TkPack
}
```

## 6. Individual widgets

### Combobox

```powershell
$box = New-TtkCombobox $root -Values @('Tokyo', 'Osaka', 'Fukuoka') -State readonly | Set-TkPack -PassThru
$box.Current(0)                                                    # Select by number
$box.Bind('<<ComboboxSelected>>', { Write-Host "Selected: $($box.Get())" })
$box['values'] = @('Sapporo', 'Sendai')                            # Replace the choices
```

With `-State readonly`, only values from the list can be entered.

### Text

Positions are strings in the form `'line.column'`. Lines start at 1 and columns at 0. **Always put them in quotes.** `'end'` is the end of the text, and `'insert'` is the position of the cursor.

```powershell
$log = New-TkText $root -Width 50 -Height 6 -Undo $true | Set-TkPack -PassThru
$log.TagConfigure('error', @{ foreground = 'red' })

$log.Insert('end', "Started`n")
$log.Insert('end', "File not found`n", 'error')             # Change the color with a tag
$log.See('end')                                             # Scroll to the end

$log.Get()                    # All text
$log.Get('1.0', '1.end')      # The first line
$log.Search('File', '1.0')    # Position of the match, or $null
```

### Listbox

```powershell
$list = New-TkListbox $root -Height 5 -SelectMode extended | Set-TkPack -PassThru
$list.Insert('end', @('Apple', 'Orange', 'Grape'))
$list.Bind('<<ListboxSelect>>', {
    $selected = $list.CurSelection() | ForEach-Object { $list.Get($_) }
    Write-Host "Selected: $($selected -join ', ')"
})
```

With `-SelectMode extended`, several items can be selected using the Ctrl and Shift keys.

### Treeview (tables)

```powershell
$root = New-Tk -Title 'Stock'
$items = @(
    [pscustomobject]@{ Name = 'Notebook'; Stock = 24; Price = 180 }
    [pscustomobject]@{ Name = 'Ballpoint pen'; Stock = 8; Price = 120 }
    [pscustomobject]@{ Name = 'Eraser'; Stock = 0; Price = 90 }
)

$tree = New-TtkTreeview $root -Columns @('Name', 'Stock', 'Price') -Show headings -Height 6 |
    Set-TkPack -Fill both -Expand -PadX 12 -PadY 12 -PassThru
$tree.Heading('Name', @{ text = 'Product'; anchor = 'w' })
$tree.Heading('Stock', @{ text = 'In stock'; anchor = 'e' })
$tree.Heading('Price', @{ text = 'Price'; anchor = 'e' })
$tree.Column('Name', @{ width = 180 })
$tree.Column('Stock', @{ width = 90; anchor = 'e' })
$tree.Column('Price', @{ width = 90; anchor = 'e' })
$tree.TagConfigure('empty', @{ foreground = 'red' })

$byId = @{}   # To find the original object by the ID of a row
foreach ($item in $items) {
    $tags = if ($item.Stock -eq 0) { 'empty' } else { '' }
    $id = $tree.Insert('', 'end', @{ values = @($item.Name, $item.Stock, $item.Price); tags = $tags })
    $byId[$id] = $item
}

$tree.Bind('<<TreeviewSelect>>', {
    foreach ($id in $tree.Selection()) { Write-Host "$($byId[$id].Name): $($byId[$id].Stock)" }
})
Start-TkMainLoop $root
```

![A table of products, stock and prices](images/en/table.png)

- To remove all rows, use `$tree.Delete($tree.Children())`.
- Read a single cell with `$tree.Set($id, 'Stock')` and write it with `$tree.Set($id, 'Stock', 10)`. The value you read is a string.
- To build a tree, pass the ID of the parent row as the first argument of `Insert()`. In this case, set `-Show` to `'tree headings'` and give the name of the item as `text`.
- [05-ProcessViewer.ps1](../examples/05-ProcessViewer.ps1) shows how to filter and sort.
- To simply view the output of a command in a table, use [`Out-TkGridView`](#viewing-and-selecting-objects-in-a-table).

### Canvas

The top left corner is (0, 0). Give the coordinates first and end with a hashtable of options. The return value is the ID of the shape.

```powershell
$root = New-Tk -Title 'Sales'
$canvas = New-TkCanvas $root -Width 360 -Height 200 -Background white | Set-TkPack -PassThru

$x = 40
foreach ($value in 60, 95, 80, 130) {
    $null = $canvas.CreateRectangle($x, (170 - $value), ($x + 48), 170, @{ fill = '#1f6feb'; outline = '' })
    $null = $canvas.CreateText(($x + 24), 184, @{ text = $value })
    $x += 76
}
$null = $canvas.CreateLine(20, 170, 340, 170, @{ fill = 'gray'; width = 2 })
Start-TkMainLoop $root
```

![A chart with four bars](images/en/canvas.png)

Use the ID to work with a shape later.

```powershell
$canvas = New-TkCanvas $root -Width 200 -Height 100 | Set-TkPack -PassThru
$ball = $canvas.CreateOval(10, 10, 40, 40, @{ fill = 'orange' })
$canvas.Move($ball, 20, 0)                            # Move right by 20
$canvas.ItemConfigure($ball, @{ fill = 'red' })       # Change the color
$canvas.TagBind($ball, '<Button-1>', { Write-Host 'Clicked' })
$canvas.Delete($ball)                                 # Remove. 'all' removes everything
```

[04-Paint.ps1](../examples/04-Paint.ps1) shows how to draw with the mouse.

### Notebook (tabs)

```powershell
$tabs = New-TtkNotebook $root | Set-TkPack -Fill both -Expand -PassThru
foreach ($title in 'General', 'Advanced') {
    $page = New-TtkFrame $tabs -Padding 12
    New-TtkLabel $page -Text "$title settings" | Set-TkPack
    $tabs.Add($page, @{ text = $title })
}
```

Pass the content of a tab to `Add()` instead of arranging it with `Set-TkPack` or similar functions.

## 7. Menus

```powershell
$root = New-Tk -Title 'Menus' -Geometry '360x200'
$wrap = New-TkBooleanVar $true
$open = { Write-Host 'Open' }

$bar = New-TkMenu $root
$file = New-TkMenu $bar
$bar.AddCascade(@{ label = 'File'; menu = $file })
$file.AddCommand(@{ label = 'Open...'; accelerator = 'Ctrl+O'; command = $open })
$file.AddCheckbutton(@{ label = 'Word wrap'; variable = $wrap })
$file.AddSeparator()
$file.AddCommand(@{ label = 'Exit'; command = { $root.Destroy() } })
$root['menu'] = $bar

# accelerator only shows the text, so register the key separately
$root.Bind('<Control-o>', $open)

# Context menu
$context = New-TkMenu $root
$context.AddCommand(@{ label = 'Copy'; command = { Write-Host 'Copy' } })
$root.Bind('<Button-3>', { $context.Popup($_.XRoot, $_.YRoot) })

Start-TkMainLoop $root
```

To change an entry later, use its number, starting at 0, as in `$file.EntryConfigure(0, @{ state = 'disabled' })`.

## 8. Dialogs

| Function | Returns |
|---|---|
| `Show-TkMessageBox` | The button that was pressed (`'yes'`, `'cancel'` and so on). Nothing if there is only an OK button |
| `Show-TkInputDialog` | The text entered |
| `Show-TkOpenFileDialog` | The path of the file, or several paths with `-Multiple` |
| `Show-TkSaveFileDialog` | The path to save to |
| `Show-TkDirectoryDialog` | The path of the folder |
| `Show-TkColorDialog` | The color in the form `'#1f6feb'` |
| `Out-TkGridView -PassThru` | The objects selected in a table ([details](#viewing-and-selecting-objects-in-a-table)) |

Dialogs return nothing when they are cancelled (`Show-TkMessageBox` returns `'cancel'`). Check the result with `if` before using it.

```powershell
if ((Show-TkMessageBox 'Delete this item?' -Title 'Confirm' -Type yesno -Icon warning) -eq 'yes') {
    Write-Host 'Deleting'
}

$types = [ordered]@{ 'Text' = '*.txt', '*.log'; 'All files' = '*.*' }
$path = Show-TkOpenFileDialog -Title 'Choose a file' -FileType $types
if ($path) { Get-Content -LiteralPath $path -TotalCount 5 }
```

Dialogs also work on their own, without calling `New-Tk`. This makes them useful for choosing a file in an ordinary script.

### Viewing and selecting objects in a table

`Out-TkGridView` shows the output of a command in a table. It is used like `Out-GridView` on Windows, and also works on Linux and macOS.

```powershell
# Only view. The next line runs while the window stays open
Get-Process | Out-TkGridView

# Let the user choose. Waits until the window is closed
$files = Get-ChildItem -File | Out-TkGridView -Title 'Choose files' -PassThru
foreach ($file in $files) { Write-Host "$($file.Name): $($file.Length) bytes" }
```

![A table of files, filtered by "log", with two of them selected](images/en/grid.png)

`-PassThru` adds an OK button and returns the selected objects themselves. To let the user choose only one, use `-OutputMode Single`.

| To | Do this |
|---|---|
| Filter | Type words into the field at the top. Only rows that contain all of them remain. |
| Filter by one column | Put the name of the column and a colon in front, as in `Name:log`. |
| Filter by a phrase with spaces | Put it in quotes, as in `"access log"`. |
| Sort | Click a column heading. Click it again to reverse the order. |
| Choose columns or copy rows | Right-click the table. Ctrl+C copies as well. Copied rows can be pasted into a spreadsheet. |

- The columns are the same as in `Format-Table`. To see others, select them first, as in `Select-Object Name, Path`.
- To show a table at the end of a script, add `-Wait`. Otherwise it may close together with the script.
- The table appears after all objects have arrived.

## 9. Windows

### Size and position

```powershell
$root.Geometry('640x400')            # Size. '640x400+100+50' also sets the position
$root.MinSize(320, 200)              # Do not allow the window to get smaller than this
$root.Resizable($true, $false)       # Only allow changing the width
$root.Center()                       # Move to the center of the screen
$root.Attributes('topmost', $true)   # Always stay on top
```

### Asking before closing

Code registered for `WM_DELETE_WINDOW` runs when the close button is pressed, instead of closing the window. Call `Destroy()` to close it.

```powershell
$root.Protocol('WM_DELETE_WINDOW', {
    if ((Show-TkMessageBox 'Do you want to exit?' -Type okcancel) -eq 'ok') { $root.Destroy() }
})
```

### Opening a second window and getting its result

Create additional windows with `New-TkToplevel`. `GrabSet()` blocks the other windows, and `WaitWindow()` waits until the window is closed.

```powershell
$root = New-Tk -Title 'Tasks'
$tasks = New-TkListbox $root -Width 40 -Height 6 | Set-TkPack -PadX 12 -PadY 12 -PassThru

function Show-TaskDialog($Parent) {
    $result = @{ Name = $null }
    $dialog = New-TkToplevel $Parent
    $dialog.Title('Add a task')
    $dialog.Transient($Parent)

    $entry = New-TtkEntry $dialog -Width 32 | Set-TkPack -PadX 16 -PadY @(16, 8) -PassThru
    New-TtkButton $dialog -Text 'Add' -Command {
        $result.Name = $entry.Get()
        $dialog.Destroy()
    } | Set-TkPack -PadY @(0, 16)

    $dialog.Center()
    $entry.Focus()
    $dialog.GrabSet()
    $Parent.WaitWindow($dialog)
    $result.Name
}

New-TtkButton $root -Text 'Add...' -Command {
    $name = Show-TaskDialog $root
    if ($name) { $tasks.Insert('end', $name) }
} | Set-TkPack -PadY @(0, 12)

Start-TkMainLoop $root
```

Without `WaitWindow()`, local variables such as `$entry` are no longer available after the function ends. In that case, add `.GetNewClosure()` to the script blocks of the buttons.

## 10. Appearance

### Themes and styles

Themes and styles determine the look of widgets starting with `New-Ttk`.

```powershell
$root = New-Tk -Title 'Styles' -Theme clam
Set-TtkStyle 'TButton' -Option @{ padding = @(12, 6) }   # All buttons
Set-TtkStyle 'Accent.TButton' -Option @{ background = '#1f6feb'; foreground = 'white' } -Map @{
    background = @('pressed', '#0b4fc4', 'active', '#3b82f6')
}

New-TtkButton $root -Text 'Normal' | Set-TkPack -Side left -PadX 16 -PadY 20
New-TtkButton $root -Text 'Accent' -Style 'Accent.TButton' | Set-TkPack -Side left -PadX @(0, 16)
Start-TkMainLoop $root
```

![A normal button and a blue button](images/en/style.png)

- Style names are `T` followed by the name of the widget, such as `TButton`, `TLabel` and `TEntry` (`Treeview` for tables). With a prefix, as in `'Accent.TButton'`, the style only applies to widgets that specify it with `-Style`.
- `-Map` contains settings for each state. The example above sets the colors while the button is held down (`pressed`) and while the pointer is over it (`active`).
- **With `vista`, the default theme on Windows, the background color of buttons cannot be changed.** Use `clam` as in the example above.
- Run `Get-TtkTheme -ListAvailable` to list the available themes.

Specify colors by name, such as `'red'`, or in the form `'#1f6feb'`.

### Fonts

```powershell
$heading = New-TkFont -Family 'Segoe UI' -Size 16 -Weight bold
New-TtkLabel $root -Text 'Heading' -Font $heading | Set-TkPack
New-TtkLabel $root -Text 'For a single widget' -Font @('Segoe UI', 12) | Set-TkPack

$heading.Configure(@{ size = 20 })                       # Updates all widgets that use it
(Get-TkFont TkDefaultFont).Configure(@{ size = 11 })     # Change the default font of labels, buttons and so on
```

The default fonts of input fields and Text are `TkTextFont` and `TkFixedFont`. Run `Get-TkFont -ListFamily` to list the installed fonts.

### Images

```powershell
$logo = New-TkPhotoImage .\logo.png
New-TtkLabel $root -Image $logo | Set-TkPack
New-TtkButton $root -Image $logo -Text 'Open' -Compound left | Set-TkPack   # Show the text as well
$root.IconPhoto($logo)                                                       # Icon of the window
```

PNG, GIF and PPM/PGM are supported, but JPEG is not. `$logo.Subsample(2)` creates an image of half the size, and `$logo.Zoom(2)` one of twice the size.

## 11. Long operations

The window does not respond until the code of a button has finished. For operations that take more than a few seconds, use one of the following methods.

### Running code in small steps or periodically

`After()` runs code once after the given time in milliseconds. To repeat it, let the code register itself again at the end.

```powershell
$root = New-Tk -Title 'Clock'
$now = New-TkStringVar
New-TtkLabel $root -TextVariable $now -Font @('Consolas', 28) | Set-TkPack -PadX 24 -PadY 16

$tick = {
    $now.Value = Get-Date -Format 'HH:mm:ss'
    $null = $root.After(1000, $tick)
}
& $tick
Start-TkMainLoop $root
```

### Running code on another thread

```powershell
$root = New-Tk -Title 'Calculation'
$status = New-TkStringVar 'Press Start'
New-TtkLabel $root -TextVariable $status -Width 36 | Set-TkPack -PadX 24 -PadY @(16, 8)
$task = @{ Shell = $null; Handle = $null }

# Check every 0.1 seconds whether the work has finished
$check = {
    if (-not $task.Handle.IsCompleted) {
        $null = $root.After(100, $check)
        return
    }
    try { $status.Value = "Result: $($task.Shell.EndInvoke($task.Handle))" }
    catch { $status.Value = "Failed: $($_.Exception.Message)" }
    $task.Shell.Dispose()
    $start.State('!disabled')
}

$start = New-TtkButton $root -Text 'Start' -Command {
    $start.State('disabled')
    $status.Value = 'Working...'
    $task.Shell = [powershell]::Create().AddScript({
        param($Limit)
        Start-Sleep -Seconds 1   # Stands for a long operation
        (1..$Limit | Measure-Object -Sum).Sum
    }).AddArgument(100)
    $task.Handle = $task.Shell.BeginInvoke()
    & $check
} | Set-TkPack -PadY @(0, 16) -PassThru

Start-TkMainLoop $root
```

- The other thread sees neither the variables nor the functions of your script. Pass the values it needs with `AddArgument()`.
- **Never touch widgets or variables such as `New-TkStringVar` from another thread.** Update the window in `After()`, like `$check` above.
- [06-BackgroundTask.ps1](../examples/06-BackgroundTask.ps1) shows how to display the progress and cancel the work.

## 12. Building tools

### Returning the input as the output of a script

Whatever follows `Start-TkMainLoop` becomes the output of the script.

```powershell
$root = New-Tk -Title 'Name'
$name = New-TkStringVar
$state = @{ Accepted = $false }

New-TtkEntry $root -TextVariable $name -Width 28 | Set-TkPack -PadX 24 -PadY @(16, 8)
New-TtkButton $root -Text 'OK' -Command { $state.Accepted = $true; $root.Destroy() } | Set-TkPack -PadY @(0, 16)
Start-TkMainLoop $root

if ($state.Accepted) { [pscustomobject]@{ Name = $name.Value } }
```

If you save this as `Read-Name.ps1`, you can get the result with `$user = .\Read-Name.ps1`.

### Starting without a visible console (Windows)

Use the following as the target of a shortcut. For 5.1, replace `pwsh` with `powershell`.

```text
pwsh -WindowStyle Hidden -File C:\Tools\MyTool.ps1
```

Without a console, errors go unnoticed, so show them in a dialog.

```powershell
$root.ReportCallbackException = {
    Show-TkMessageBox $_.Exception.Message -Title 'Error' -Icon error
}
```

This covers errors in code that is run by buttons, `Bind` and so on.

## Troubleshooting

| Symptom | Cause and solution |
|---|---|
| A widget does not appear | It has not been arranged. Use `Set-TkPack` or a similar function, also for its parent. |
| The window disappears immediately or freezes | `Start-TkMainLoop $root` is missing, or a long operation is running ([chapter 11](#11-long-operations)). |
| `cannot use geometry manager grid inside ...` | pack and grid are mixed in the same parent ([chapter 3](#3-layout)). |
| The code of a button runs at startup | Write `-Command { code }` instead of `-Command (code)`. |
| A value assigned to a variable is lost | Assignments in script blocks do not reach the outside ([chapter 5](#things-to-know-about-variables)). |
| A variable for a widget is `$null` | Add `-PassThru` to the function that arranges the widget. |
| Output of a script block does not appear | Output of buttons and similar code is discarded. Use `Write-Host`. |
| The color of a button does not change | The default theme on Windows does not allow it ([chapter 10](#10-appearance)). |
| Characters are garbled | On 5.1, save the script as "UTF-8 with BOM". |

An error in the code of a button or similar does not end the application. The console shows the error and the line where it occurred.

## Learning more

```powershell
Get-Command -Module PSTkUI                 # List the functions
Get-Help Show-TkOpenFileDialog -Full     # Show how to use a function
$root | Get-Member -MemberType Method    # List the methods of a widget
```

- The [Tk manual](https://www.tcl-lang.org/man/tcl8.6/TkCmd/contents.htm) explains the options of the widgets. Parameters in PSTkUI have the same names as the options in Tk.
- Information about tkinter is useful as well. See the [table in the README](../README.md#coming-from-tkinter) for how to translate it.
- For features without a dedicated method, call Tk directly with `$text.Call('yview', 'moveto', 0.5)` or `$root.Eval('Tcl script')`.
- The [examples](../examples) folder contains complete applications.
