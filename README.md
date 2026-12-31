# PSTkUI

[日本語](README.ja.md)

Build GUIs from PowerShell with Tk, in the style of Python's tkinter.

- Works on Windows PowerShell 5.1, and on PowerShell 7.x for Windows, Linux and macOS.
- Includes Tcl/Tk 8.6. You do not need Python or Tcl, and the module never connects to a network.
- Uses the native look on Windows and macOS, and is sharp on high-DPI displays.
- Messages and help are available in English and Japanese.

## Supported platforms

| Platform | Requirements | Tested |
|---|---|---|
| Windows (x64) | Windows PowerShell 5.1 or PowerShell 7.x | Yes |
| Linux (x64) | PowerShell 7.x, glibc 2.17 or later, a desktop with X11 or XWayland | Yes, on Ubuntu 24.04 (WSL2) |
| Linux (ARM64) | Same as above | Not yet |
| macOS 11 or later (Intel, Apple silicon) | PowerShell 7.x | Not yet |

## Installation

Install the module from the [PowerShell Gallery](https://www.powershellgallery.com/packages/PSTkUI). You do not need administrator rights.

PowerShell 7.4 or later:

```powershell
Install-PSResource PSTkUI
```

Windows PowerShell 5.1, and PowerShell 7 up to 7.3:

```powershell
Install-Module PSTkUI -Scope CurrentUser
```

Enter `Y` when asked whether to trust the repository `PSGallery`. Windows PowerShell 5.1 may first ask to install the NuGet provider. Enter `Y` there as well.

To update to a new version, use `Update-PSResource PSTkUI` or `Update-Module PSTkUI`, respectively.

If Windows PowerShell 5.1 does not allow running scripts, enable them with this command.

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### Without the gallery

Copy the `PSTkUI` folder of this repository to one of these locations. You can also load it without copying it by giving its location, as in `Import-Module ./PSTkUI`.

| Version | Location |
|---|---|
| PowerShell 7.x (Windows) | `Documents\PowerShell\Modules` |
| PowerShell 7.x (Linux, macOS) | `~/.local/share/powershell/Modules` |
| Windows PowerShell 5.1 | `Documents\WindowsPowerShell\Modules` |

## Getting started

```powershell
Import-Module PSTkUI

$root = New-Tk -Title 'Hello' -Geometry '300x120'
$name = New-TkStringVar 'world'

New-TtkEntry $root -TextVariable $name | Set-TkPack -PadY 12
New-TtkButton $root -Text 'Greet' -Command {
    Show-TkMessageBox "Hello, $($name.Value)!"
} | Set-TkPack

Start-TkMainLoop $root
```

The [guide](docs/guide.md) explains widgets, layout, events, dialogs and more, with examples.

## An alternative to Out-GridView

`Out-TkGridView` (0.2.0 or later) corresponds to `Out-GridView`, and also works on Linux and macOS.

```powershell
Get-Process | Out-TkGridView                                          # View in a table
$files = Get-ChildItem | Out-TkGridView -Title 'Select' -PassThru     # Get the selected objects
```

![A table to filter and select files](docs/images/en/grid.png)

It has the same parameters (`-Title`, `-Wait`, `-OutputMode`, `-PassThru`), and also filters, sorts, hides columns and copies rows. These are the differences:

- The table appears after all objects have arrived.
- There is no "Add criteria". Instead, type the name of a column into the filter, as in `Name:power`.
- Columns that only contain numbers are sorted as numbers, even if they are strings from a CSV file.

## Coming from tkinter

| tkinter | PSTkUI |
|---|---|
| `root = tk.Tk()` | `$root = New-Tk` |
| `tk.Button(root, text="OK", command=f)` | `New-TkButton $root -Text 'OK' -Command { ... }` |
| `ttk.Button(root, ...)` | `New-TtkButton $root ...` |
| `w.pack(side="left", fill="x")` | `$w \| Set-TkPack -Side left -Fill x` or `$w.Pack(@{ side = 'left'; fill = 'x' })` |
| `w.grid(row=0, column=1)` | `$w \| Set-TkGrid 0 1` or `$w.Grid(@{ row = 0; column = 1 })` |
| `w["text"] = "x"` / `w.config(text="x")` | `$w['text'] = 'x'` / `$w.Configure(@{ text = 'x' })` |
| `w.bind("<Button-1>", lambda e: ...)` | `$w.Bind('<Button-1>', { $_.X })` |
| `tk.StringVar(value="a")` | `New-TkStringVar 'a'` (the value is in `.Value`) |
| `root.after(1000, f)` | `$root.After(1000, { ... })` |
| `messagebox.askyesno(...)` | `Show-TkMessageBox '...' -Type yesno` |
| `filedialog.askopenfilename()` | `Show-TkOpenFileDialog` |
| `root.mainloop()` | `Start-TkMainLoop $root` or `$root.MainLoop()` |

- Method names are the `snake_case` names of tkinter in `PascalCase` (`winfo_width()` becomes `WinfoWidth()`).
- Options have the same names as in Tk and can be completed with the Tab key.
- Add `-PassThru` to functions such as `Set-TkPack` to store the widget in a variable.
- For features without a dedicated method, use `$widget.Call('subcommand', arguments...)` or `$root.Eval('Tcl script')`.

Run `Get-Command -Module PSTkUI` to list the functions, and `Get-Help New-Tk -Full` to see how to use one.

## Callbacks

These variables are available in script blocks passed to `-Command` or `Bind`.

| Variable | Content |
|---|---|
| `$_` | For `Bind`, the event (`X`, `Y`, `KeySym`, `Delta` and so on). For `-ValidateCommand`, the edit (`NewValue` and so on). Otherwise, the first argument. |
| `$this` | The widget |

When a script block passed to `Bind` returns `'break'`, the default behavior that would follow is skipped.

### Common pitfalls

- **Assignments to outer variables are lost.** Instead of `$count++`, use `.Value` of a `New-TkIntVar`, an entry of a hashtable, or `$script:count`.
- **Callbacks created in a loop need `.GetNewClosure()`.** Without it, every button uses the last value. With it, functions of the same script may not be visible, so put the code in a script block variable and call it with `& $variable`.
- **Output of callbacks is not shown.** Use `Write-Host` to print something. Errors appear in the console, and the application keeps running.
- **Long operations freeze the window.** Run them on another thread and pick up the result with `After`. See [examples/06-BackgroundTask.ps1](examples/06-BackgroundTask.ps1).
- **Quote the indices of Text, as in `'1.10'`.** Without quotes they are numbers and cause an error.
- **On Windows, the default vista theme ignores background colors of `New-TtkButton` and similar widgets.** Switch themes with `Set-TtkTheme clam`, or use `New-TkButton`.

## Languages

Messages, the windows of `Show-TkInputDialog` and `Out-TkGridView`, and `Get-Help` follow the display language of PowerShell (`$PSUICulture`). Languages other than English and Japanese fall back to English.

To choose the language of the messages, set it at the beginning of your script.

```powershell
[cultureinfo]::CurrentUICulture = 'en-US'
```

Error messages from Tk itself are always in English. On Windows and macOS, the operating system chooses the language of message boxes and file dialogs. On Linux, they follow PowerShell as well.

## Differences between platforms

- **Appearance.** Linux has no native theme, and the default looks dated. Try `New-Tk -Theme clam`.
- **Fonts.** Fonts such as Segoe UI only exist on Windows. Other platforms substitute them. To show Japanese on Linux, a Japanese font has to be installed.
- **Mouse wheel.** On Linux, bind `<Button-4>` (up) and `<Button-5>` (down) instead of `<MouseWheel>`.
- **Menu bar.** On macOS, it appears at the top of the screen.
- **Process.** On Linux and macOS, Tk runs in a separate process named `tclsh8.6`, which ends with the last window. macOS requires this, because it only allows windows on the main thread of a process.
- **Downloads on macOS.** If you downloaded the module with a browser, macOS may block the bundled Tcl/Tk. If you trust the source, run `xattr -dr com.apple.quarantine <path to PSTkUI>`.

On platforms without a bundled Tcl/Tk, such as Alpine Linux, you can use an installed Tcl/Tk 8.6. Set the environment variable before importing the module.

```powershell
$env:PSTKUI_TCLSH = '/usr/bin/tclsh8.6'
```

## Examples

| File | Content |
|---|---|
| [01-Hello.ps1](examples/01-Hello.ps1) | Labels and a button |
| [02-Form.ps1](examples/02-Form.ps1) | An input form with validation that returns its result |
| [03-TextEditor.ps1](examples/03-TextEditor.ps1) | Menus, shortcuts and file dialogs |
| [04-Paint.ps1](examples/04-Paint.ps1) | Canvas and mouse input |
| [05-ProcessViewer.ps1](examples/05-ProcessViewer.ps1) | A table with filtering, sorting and periodic updates |
| [06-BackgroundTask.ps1](examples/06-BackgroundTask.ps1) | Work on another thread with a progress bar |

## Limitations

- On Windows, only the 64-bit (x64) version of PowerShell is supported, not the 32-bit and ARM64 versions.
- Does not work in Constrained Language Mode.
- Supports PNG, GIF and PPM/PGM images. JPEG cannot be loaded.
- Emoji are shown in a single color (a limitation of Tk 8.6).

## Development

```powershell
.\tests\Run-Tests.ps1
```

This runs all tests in parallel and needs no additional modules. On Windows, it covers both 5.1 and 7.x. Some small windows appear during the tests and close by themselves.

To test the separate process on Windows, set `PSTKUI_TCLSH` to `C:\Program Files\Git\ucrt64\bin\tclsh86.exe` of Git for Windows first.

| Location | Content |
|---|---|
| `PSTkUI\src` | C# code that calls Tcl/Tk. It is compiled when the module is imported. Use C# 5 syntax to support 5.1. `NativeEngine.cs` is for Windows. `ProcessEngine.cs` and `host.tcl` are for Linux and macOS. |
| `PSTkUI\Functions` | The exported functions and their English help |
| `PSTkUI\en-US`, `PSTkUI\ja-JP` | Messages (`PSTkUI.Messages.psd1`) and generated help (`PSTkUI-help.xml`). `ja.msg` translates the dialogs of Tk on Linux. |
| `PSTkUI\Data` | Options of each widget (generated) |
| `PSTkUI\runtime` | The bundled Tcl/Tk |
| `docs` | The guide in both languages. The tests run its code and check that both versions match, so change them together. |
| `tools\help\ja-JP.ps1` | Japanese translation of the help |
| `tools\Update-Help.ps1` | Regenerates the help. Run it after changing help texts or parameters. |
| `tools\Copy-TkRuntime.ps1` | Copies Tcl/Tk for Windows from Git for Windows again |
| `tools\Get-TkRuntime.ps1` | Downloads Tcl/Tk for Linux and macOS from conda-forge again |
| `tools\Update-WidgetOption.ps1` | Regenerates the list of options |
| `tools\Set-Bom.ps1` | Adds a BOM to the sources. Without it, 5.1 misreads non-ASCII text. |

After changing the C# code, import the module in a new PowerShell session.

To add a language, create `PSTkUI\<culture>\PSTkUI.Messages.psd1` and `tools\help\<culture>.ps1` based on the Japanese files, and run `tools\Update-Help.ps1`.

## Bundled software

All files in `PSTkUI\runtime` are unmodified copies. Include the license files when you redistribute them. Each platform folder contains its own.

| Name | Windows | Linux, macOS | License |
|---|---|---|---|
| Tcl/Tk | 8.6.18 | 8.6.13 | [LICENSE.tcltk.txt](PSTkUI/runtime/win-x64/LICENSE.tcltk.txt) |
| zlib | 1.4 | 1.3.2 | [LICENSE.zlib.txt](PSTkUI/runtime/win-x64/LICENSE.zlib.txt) |
| libXft (Linux only) | - | 2.3.9 | [LICENSE.libxft.txt](PSTkUI/runtime/linux-x64/LICENSE.libxft.txt) |

The files for Windows come from Git for Windows 2.56.1 (MSYS2 ucrt64 builds), and those for Linux and macOS from conda-forge.

## License

PSTkUI is available under the [MIT License](LICENSE). The bundled software listed above has its own licenses.
