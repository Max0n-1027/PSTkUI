# PSTkUI

[English](README.md)

PowerShell から Tk を使って GUI を作るモジュールです。Python の tkinter と同じ考え方で書けます。

- Windows PowerShell 5.1 と、Windows、Linux、macOS の PowerShell 7.x で動きます。
- Tcl/Tk 8.6 を同梱しています。Python や Tcl のインストールは不要で、ネットワークにも接続しません。
- Windows と macOS では OS 標準の外観になり、高 DPI の画面でもくっきり表示されます。
- メッセージとヘルプは英語と日本語に対応しています。

## 対応環境

| 環境 | 条件 | 動作確認 |
|---|---|---|
| Windows (x64) | Windows PowerShell 5.1 または PowerShell 7.x | 済み |
| Linux (x64) | PowerShell 7.x、glibc 2.17 以降、X11 または XWayland を使えるデスクトップ環境 | Ubuntu 24.04 (WSL2) で済み |
| Linux (ARM64) | 同上 | 未確認 |
| macOS 11 以降 (Intel、Apple シリコン) | PowerShell 7.x | 未確認 |

## インストール

[PowerShell ギャラリー](https://www.powershellgallery.com/packages/PSTkUI)からインストールします。管理者権限は不要です。

PowerShell 7.4 以降:

```powershell
Install-PSResource PSTkUI
```

Windows PowerShell 5.1 と、7.3 以前の PowerShell 7:

```powershell
Install-Module PSTkUI -Scope CurrentUser
```

リポジトリ `PSGallery` を信頼するか確認されたら、`Y` を入力してください。Windows PowerShell 5.1 では、最初に NuGet プロバイダーのインストールも確認されることがあります。その場合も `Y` を入力します。

新しい版への更新には、それぞれ `Update-PSResource PSTkUI` と `Update-Module PSTkUI` を使います。

Windows PowerShell 5.1 でスクリプトの実行が禁止されている場合は、次のコマンドで許可します。

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### ギャラリーを使わない場合

このリポジトリの `PSTkUI` フォルダーを、次の場所にコピーします。コピーせずに `Import-Module ./PSTkUI` のように場所を指定して読み込むこともできます。

| 版 | コピー先 |
|---|---|
| PowerShell 7.x (Windows) | `ドキュメント\PowerShell\Modules` |
| PowerShell 7.x (Linux、macOS) | `~/.local/share/powershell/Modules` |
| Windows PowerShell 5.1 | `ドキュメント\WindowsPowerShell\Modules` |

## 使い始める

```powershell
Import-Module PSTkUI

$root = New-Tk -Title 'Hello' -Geometry '300x120'
$name = New-TkStringVar '世界'

New-TtkEntry $root -TextVariable $name | Set-TkPack -PadY 12
New-TtkButton $root -Text 'あいさつ' -Command {
    Show-TkMessageBox "こんにちは、$($name.Value)!"
} | Set-TkPack

Start-TkMainLoop $root
```

部品の種類、配置、イベント、ダイアログなどの使い方は、[使い方ガイド](docs/guide.ja.md)で例を挙げて説明しています。

## Out-GridView の代わりに使う

`Out-TkGridView` (0.2.0 以降) は、`Out-GridView` に相当するコマンドです。Linux と macOS でも動きます。

```powershell
Get-Process | Out-TkGridView                                          # 表で見る
$files = Get-ChildItem | Out-TkGridView -Title '選択' -PassThru       # 選んだものを受け取る
```

![ファイルの一覧を絞り込んで選ぶ表](docs/images/ja/grid.png)

パラメーター (`-Title`、`-Wait`、`-OutputMode`、`-PassThru`) と、絞り込み、並べ替え、列の選択、コピーの機能は同じです。次の点が異なります。

- 表は、すべてのオブジェクトが届いてから表示されます。
- 「条件の追加」はありません。代わりに、絞り込みの欄に `Name:power` のように列名を付けて入力します。
- 数字だけの列は、CSV から読み込んだ文字列でも数値として並べ替えます。

## tkinter との対応

| tkinter | PSTkUI |
|---|---|
| `root = tk.Tk()` | `$root = New-Tk` |
| `tk.Button(root, text="OK", command=f)` | `New-TkButton $root -Text 'OK' -Command { ... }` |
| `ttk.Button(root, ...)` | `New-TtkButton $root ...` |
| `w.pack(side="left", fill="x")` | `$w \| Set-TkPack -Side left -Fill x` または `$w.Pack(@{ side = 'left'; fill = 'x' })` |
| `w.grid(row=0, column=1)` | `$w \| Set-TkGrid 0 1` または `$w.Grid(@{ row = 0; column = 1 })` |
| `w["text"] = "x"` / `w.config(text="x")` | `$w['text'] = 'x'` / `$w.Configure(@{ text = 'x' })` |
| `w.bind("<Button-1>", lambda e: ...)` | `$w.Bind('<Button-1>', { $_.X })` |
| `tk.StringVar(value="a")` | `New-TkStringVar 'a'` (値は `.Value`) |
| `root.after(1000, f)` | `$root.After(1000, { ... })` |
| `messagebox.askyesno(...)` | `Show-TkMessageBox '...' -Type yesno` |
| `filedialog.askopenfilename()` | `Show-TkOpenFileDialog` |
| `root.mainloop()` | `Start-TkMainLoop $root` または `$root.MainLoop()` |

- メソッド名は、tkinter の `snake_case` を `PascalCase` にしたものです (`winfo_width()` → `WinfoWidth()`)。
- オプションの名前は Tk と同じで、Tab キーで補完できます。
- `Set-TkPack` などに `-PassThru` を付けると、配置したウィジェットを変数に受け取れます。
- 専用のメソッドがない機能は、`$widget.Call('サブコマンド', 引数...)` や `$root.Eval('Tcl スクリプト')` で呼び出せます。

関数の一覧は `Get-Command -Module PSTkUI`、使い方は `Get-Help New-Tk -Full` で確認できます。

## コールバック

`-Command` や `Bind` に渡すスクリプトブロックの中では、次の変数が使えます。

| 変数 | 内容 |
|---|---|
| `$_` | `Bind` ではイベントの情報 (`X`、`Y`、`KeySym`、`Delta` など)、`-ValidateCommand` では入力の情報 (`NewValue` など)、それ以外では最初の引数 |
| `$this` | 操作されたウィジェット |

`Bind` のスクリプトブロックが `'break'` を返すと、その後の既定の動作を止められます。

### 間違えやすい点

- **外側の変数への代入は残りません。** `$count++` ではなく、`New-TkIntVar` の `.Value`、Hashtable の要素、`$script:count` のいずれかを使ってください。
- **ループの中で作るコールバックには `.GetNewClosure()` が必要です。** 付けないと、すべてのボタンが最後の値を使います。付けた場合は、同じスクリプトの関数が見えなくなることがあるため、処理をスクリプトブロックの変数に入れて `& $変数` で呼んでください。
- **コールバックの出力は画面に出ません。** 確認には `Write-Host` を使ってください。エラーはコンソールに表示され、アプリは動き続けます。
- **時間のかかる処理は画面を固まらせます。** 別スレッドで実行し、`After` で結果を確認してください。[examples/06-BackgroundTask.ps1](examples/06-BackgroundTask.ps1) に例があります。
- **Text の位置は `'1.10'` のように引用符で囲みます。** 囲まないと数値として扱われ、エラーになります。
- **Windows 標準の vista テーマでは、`New-TtkButton` などの背景色が変わりません。** `Set-TtkTheme clam` に切り替えるか、`New-TkButton` を使ってください。

## 表示言語

メッセージ、`Show-TkInputDialog` と `Out-TkGridView` の画面、`Get-Help` は、PowerShell の表示言語 (`$PSUICulture`) に従います。英語と日本語以外の言語では英語になります。

メッセージの言語を指定するには、スクリプトの最初で設定します。

```powershell
[cultureinfo]::CurrentUICulture = 'ja-JP'
```

Tk 自体のエラーメッセージは常に英語です。メッセージボックスやファイルダイアログの言語は、Windows と macOS では OS の設定に、Linux では PowerShell の表示言語に従います。

## 環境による違い

- **外観**: Linux には標準のテーマがなく、既定の見た目は古風です。`New-Tk -Theme clam` を試してください。
- **フォント**: Meiryo UI などは Windows にしかなく、ほかの環境では別のフォントで表示されます。Linux で日本語を表示するには、日本語フォントのインストールが必要です。
- **マウスホイール**: Linux では `<MouseWheel>` の代わりに、`<Button-4>` (上) と `<Button-5>` (下) を Bind してください。
- **メニューバー**: macOS では画面の上端に表示されます。
- **プロセス**: Linux と macOS では、Tk を `tclsh8.6` という別のプロセスで動かします。最後のウィンドウを閉じると終了します。macOS ではプロセスのメインスレッドでしかウィンドウを扱えないためです。
- **macOS でのダウンロード**: ブラウザーでダウンロードした場合、同梱の Tcl/Tk が macOS にブロックされることがあります。入手元を信頼できるなら、`xattr -dr com.apple.quarantine <PSTkUI のパス>` を実行してください。

Alpine Linux など、Tcl/Tk を同梱していない環境では、インストール済みの Tcl/Tk 8.6 を使えます。モジュールを読み込む前に環境変数を設定してください。

```powershell
$env:PSTKUI_TCLSH = '/usr/bin/tclsh8.6'
```

## サンプル

サンプルのコメントと画面は英語です。

| ファイル | 内容 |
|---|---|
| [01-Hello.ps1](examples/01-Hello.ps1) | ラベルとボタン |
| [02-Form.ps1](examples/02-Form.ps1) | 入力フォーム、入力の検証、結果の受け取り |
| [03-TextEditor.ps1](examples/03-TextEditor.ps1) | メニュー、ショートカット、ファイルダイアログ |
| [04-Paint.ps1](examples/04-Paint.ps1) | Canvas とマウス操作 |
| [05-ProcessViewer.ps1](examples/05-ProcessViewer.ps1) | 表、絞り込み、並べ替え、定期更新 |
| [06-BackgroundTask.ps1](examples/06-BackgroundTask.ps1) | 別スレッドの処理と進行状況 |

## 制限

- Windows では 64 ビット (x64) 版の PowerShell だけに対応します。32 ビット版と ARM64 版では動きません。
- 制約付き言語モード (Constrained Language Mode) では動きません。
- 画像は PNG、GIF、PPM/PGM に対応します。JPEG は読み込めません。
- 絵文字は単色で表示されます (Tk 8.6 の仕様)。

## 開発

```powershell
.\tests\Run-Tests.ps1
```

すべてのテストを並行して実行します。Windows では 5.1 と 7.x の両方が対象です。追加のモジュールは不要です。テスト中は小さなウィンドウがいくつか表示され、自動で閉じます。

別プロセスで動かす方式を Windows でテストするには、先に `PSTKUI_TCLSH` に Git for Windows の `C:\Program Files\Git\ucrt64\bin\tclsh86.exe` を設定します。

| 場所 | 内容 |
|---|---|
| `PSTkUI\src` | Tcl/Tk を呼び出す C# のコード。読み込み時にコンパイルされます。5.1 に合わせて C# 5 の文法で書きます。`NativeEngine.cs` は Windows 用、`ProcessEngine.cs` と `host.tcl` は Linux と macOS 用です。 |
| `PSTkUI\Functions` | 公開する関数と、その英語のヘルプ |
| `PSTkUI\en-US`、`PSTkUI\ja-JP` | メッセージ (`PSTkUI.Messages.psd1`) と、生成されたヘルプ (`PSTkUI-help.xml`)。`ja.msg` は Linux で Tk が描くダイアログの日本語訳です。 |
| `PSTkUI\Data` | ウィジェットのオプション一覧 (自動生成) |
| `PSTkUI\runtime` | 同梱の Tcl/Tk |
| `docs` | 使い方ガイド (英語と日本語)。載せたコードはテストで実行し、両言語で一致するかも確認するので、変更するときは両方を直してください。 |
| `tools\help\ja-JP.ps1` | ヘルプの日本語訳 |
| `tools\Update-Help.ps1` | ヘルプを作り直します。ヘルプの文章やパラメーターを変えたら実行してください。 |
| `tools\Copy-TkRuntime.ps1` | Git for Windows から Windows 用の Tcl/Tk を取り込み直します |
| `tools\Get-TkRuntime.ps1` | conda-forge から Linux と macOS 用の Tcl/Tk を取り込み直します |
| `tools\Update-WidgetOption.ps1` | オプション一覧を作り直します |
| `tools\Set-Bom.ps1` | ソースに BOM を付けます。5.1 は BOM がないと日本語を正しく読めません。 |

C# のコードを変更した後は、新しい PowerShell で読み込み直してください。

言語を追加するには、日本語のファイルを参考に `PSTkUI\<カルチャ名>\PSTkUI.Messages.psd1` と `tools\help\<カルチャ名>.ps1` を作り、`tools\Update-Help.ps1` を実行します。

## 同梱しているソフトウェア

`PSTkUI\runtime` のファイルは、配布元のものをそのまま使っています。再配布するときは、環境ごとのフォルダーにあるライセンス文も一緒に配布してください。

| 名前 | Windows | Linux、macOS | ライセンス |
|---|---|---|---|
| Tcl/Tk | 8.6.18 | 8.6.13 | [LICENSE.tcltk.txt](PSTkUI/runtime/win-x64/LICENSE.tcltk.txt) |
| zlib | 1.4 | 1.3.2 | [LICENSE.zlib.txt](PSTkUI/runtime/win-x64/LICENSE.zlib.txt) |
| libXft (Linux のみ) | - | 2.3.9 | [LICENSE.libxft.txt](PSTkUI/runtime/linux-x64/LICENSE.libxft.txt) |

Windows 用は Git for Windows 2.56.1 (MSYS2 ucrt64 ビルド)、Linux と macOS 用は conda-forge から取り込みました。

## ライセンス

PSTkUI は [MIT ライセンス](LICENSE)で公開しています。上記の同梱ソフトウェアには、それぞれのライセンスが適用されます。
