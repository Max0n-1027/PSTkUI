# PSTkUI 使い方ガイド

[English](guide.md) | [README に戻る](../README.ja.md)

PSTkUI で GUI を作る方法を、最初のウィンドウから順に説明します。Tk や tkinter の経験は必要ありません。

**コード例の読み方**: `New-Tk` を含む例は、そのまま実行できます。含まない例は抜粋で、`$root` にウィンドウが入っている前提です。

- [準備](#準備)
- 基本: [1. 最初のウィンドウ](#1-最初のウィンドウ) / [2. ウィジェット](#2-ウィジェット) / [3. 配置](#3-配置) / [4. 変数](#4-変数) / [5. 操作への応答](#5-操作への応答)
- 部品: [6. ウィジェット別の使い方](#6-ウィジェット別の使い方) / [7. メニュー](#7-メニュー) / [8. ダイアログ](#8-ダイアログ) / [9. ウィンドウ](#9-ウィンドウ) / [10. 見た目](#10-見た目)
- 応用: [11. 時間のかかる処理](#11-時間のかかる処理) / [12. ツールとして使う](#12-ツールとして使う)
- [困ったとき](#困ったとき) / [さらに調べる](#さらに調べる)

## 準備

[README の手順](../README.ja.md#インストール)でインストールすると、次の 1 行で使えるようになります。

```powershell
Import-Module PSTkUI
```

インストールせずに使う場合は、`Import-Module C:\Tools\PSTkUI` のように `PSTkUI` フォルダーの場所を指定します。以降の例では、この行を省略します。

> **Windows PowerShell 5.1 を使う場合**: 日本語を含むスクリプトは「UTF-8 (BOM 付き)」で保存してください。BOM がないと文字化けします。

## 1. 最初のウィンドウ

```powershell
$root = New-Tk -Title 'あいさつ'
$name = New-TkStringVar 'PowerShell'

New-TtkLabel $root -Text '名前' | Set-TkPack -PadX 24 -PadY @(16, 4)
$entry = New-TtkEntry $root -TextVariable $name -Width 28 | Set-TkPack -PadX 24 -PassThru
New-TtkButton $root -Text 'あいさつする' -Command {
    Show-TkMessageBox "こんにちは、$($name.Value) さん"
} | Set-TkPack -PadY 16

$entry.Focus()
Start-TkMainLoop $root
```

![名前の入力欄とボタンがあるウィンドウ](images/ja/hello.png)

どのスクリプトも、この 4 つの手順でできています。

1. `New-Tk` で**ウィンドウを作る**。
2. `New-TtkLabel` などで**部品 (ウィジェット) を作る**。最初の引数は、部品を入れる親です。
3. `Set-TkPack` などで**配置する**。配置するまで画面には表示されません。
4. `Start-TkMainLoop` で**表示して操作を待つ**。ウィンドウを閉じるまで、次の行には進みません。

部品を後で操作する場合は、上の `$entry` のように、配置する関数に `-PassThru` を付けて変数に入れます。

## 2. ウィジェット

### 種類

| 用途 | 関数 | 値の読み書き |
|---|---|---|
| 文字や画像を表示する | `New-TtkLabel` | `['text']` |
| ボタン | `New-TtkButton` | |
| 1 行の入力 | `New-TtkEntry` | `.Get()`、`.Set()` |
| 選択肢から選ぶ | `New-TtkCombobox` | `.Get()`、`.Set()` |
| 数値を増減する | `New-TtkSpinbox` | `.Get()`、`.Set()` |
| オンとオフを切り替える | `New-TtkCheckbutton` | `-Variable` の変数 |
| 1 つだけ選ぶ | `New-TtkRadiobutton` | `-Variable` の変数 |
| つまみで値を選ぶ | `New-TtkScale` | `.Get()`、`.Set()` |
| 複数行の文章 | `New-TkText` | `.Get()`、`.Set()` |
| 一覧 | `New-TkListbox` | `.Get()`、`.CurSelection()` |
| 表やツリー | `New-TtkTreeview` | `.Values()`、`.Selection()` |
| 図形 | `New-TkCanvas` | |
| 進行状況 | `New-TtkProgressbar` | `-Variable` の変数 |
| 部品をまとめる | `New-TtkFrame`、`New-TtkLabelFrame` | |
| タブ、仕切り | `New-TtkNotebook`、`New-TtkPanedWindow` | |

`New-TtkButton` と `New-TkButton` のように、両方ある部品もあります。`New-Ttk` で始まるほうは OS に合った外観になるので、通常はこちらを使います。`New-Tk` で始まるほうは、部品ごとに背景色などを自由に変えられます。

### オプションの変更

作るときはパラメーターで指定し、後から変えるときは `[ ]` か `Configure()` を使います。

```powershell
$label = New-TtkLabel $root -Text '準備中' | Set-TkPack -PassThru

$label['text'] = '完了'                                     # 1 つ変える
$label.Configure(@{ text = '完了'; foreground = 'green' })  # まとめて変える
$label['text']                                              # 読み取る (常に文字列)
```

使えるオプションは、`New-TtkLabel $root -` まで入力して Tab キーを押すと順に表示されます。

### 有効と無効

```powershell
$save = New-TtkButton $root -Text '保存' -State disabled | Set-TkPack -PassThru
$null = $save.State('!disabled')   # 有効にする
$null = $save.State('disabled')    # 無効にする
$save.InState('disabled')          # 無効なら True
```

`State()` は `New-Ttk` で始まる部品のメソッドです。`New-TkText` などでは `$text['state'] = 'disabled'` と `'normal'` で切り替えます。無効にした Text には、スクリプトからも書き込めません。

### 隠す、削除する

```powershell
$note = New-TtkLabel $root -Text 'メモ' | Set-TkPack -PassThru
$note.PackForget()   # 隠す。もう一度 Set-TkPack で配置すると表示される
$note.Destroy()      # 削除する。元には戻せない
```

`Set-TkGrid` で配置した部品は `GridRemove()` で隠します。`Grid()` を呼ぶと、同じ位置に戻ります。

## 3. 配置

| 関数 | 向いている用途 |
|---|---|
| `Set-TkPack` | 上下や左右に順に並べる。ツールバーや画面全体の構成 |
| `Set-TkGrid` | 行と列にそろえる。入力フォーム |
| `Set-TkPlace` | 座標や割合で指定する。重ねて表示する場合など |

**同じ親の中で `Set-TkPack` と `Set-TkGrid` を混ぜるとエラーになります。** 両方使いたいときは、`New-TtkFrame` で分けてください。

### 入力フォーム (grid)

```powershell
$root = New-Tk -Title '接続先'
$form = New-TtkFrame $root -Padding 16 | Set-TkPack -Fill both -Expand -PassThru
$form.GridColumnConfigure(1, @{ weight = 1 })   # 列 1 を横に伸ばす

New-TtkLabel $form -Text 'サーバー' | Set-TkGrid 0 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkEntry $form -Width 30 | Set-TkGrid 0 1 -Sticky ew -PadY 4
New-TtkLabel $form -Text 'ポート' | Set-TkGrid 1 0 -Sticky w -PadX @(0, 12) -PadY 4
New-TtkSpinbox $form -From 1 -To 65535 | Set-TkGrid 1 1 -Sticky ew -PadY 4

# ボタンだけの Frame を作り、その中では pack で並べる
$buttons = New-TtkFrame $form | Set-TkGrid 2 0 -ColumnSpan 2 -Sticky e -PadY @(12, 0) -PassThru
New-TtkButton $buttons -Text '接続' | Set-TkPack -Side left -PadX 8
New-TtkButton $buttons -Text '閉じる' -Command { $root.Destroy() } | Set-TkPack -Side left

Start-TkMainLoop $root
```

![サーバーとポートの入力欄が並ぶフォーム](images/ja/form.png)

- `Set-TkGrid 0 1` は、行 0、列 1 に置くという意味です。番号は 0 から始まります。
- `-Sticky` は、マスの中で寄せる方向です。`w` は左寄せ、`e` は右寄せで、`ew` は横幅いっぱい、`nsew` はマス全体に広がります。
- `GridColumnConfigure` と `GridRowConfigure` の `weight` を 1 以上にすると、ウィンドウを広げたときにその列や行が伸びます。
- `-PadX @(0, 12)` は、左に 0、右に 12 の余白です。`-PadX 12` なら左右とも 12 になります。

### 画面全体の構成 (pack)

```powershell
$root = New-Tk -Title 'メモ' -Geometry '520x320'

$toolbar = New-TtkFrame $root -Padding 6 | Set-TkPack -Side top -Fill x -PassThru
New-TtkButton $toolbar -Text '消去' -Command { $text.Clear() } | Set-TkPack -Side left
New-TtkLabel $root -Text '準備完了' -Padding 6 | Set-TkPack -Side bottom -Fill x

$scroll = New-TtkScrollbar $root | Set-TkPack -Side right -Fill y -PassThru
$text = New-TkText $root | Set-TkPack -Side left -Fill both -Expand -PassThru
Connect-TkScrollbar $scroll $text

Start-TkMainLoop $root
```

- `-Side` は寄せる辺、`-Fill` は広げる方向です。`-Expand` を付けた部品が、余った場所を使います。
- **先に配置した部品から順に場所を取ります。** ツールバー、ステータス行、スクロールバーを先に、残りを埋める部品を最後に配置してください。逆にすると、ウィンドウを小さくしたときにスクロールバーなどが隠れます。
- 横のスクロールバーは `New-TtkScrollbar $root -Orient horizontal` で作ります。Text では `-Wrap none` も必要です。

### 大きさ

- `-Geometry` を省略すると、ウィンドウは中身に合った大きさになります。
- 数値の単位はピクセルです。Entry、Label、Button、Text の `-Width` は文字数、Text と Listbox の `-Height` は行数で指定します。
- `-PadX '12p'` のようにポイントで指定すると、余白が画面の拡大率に応じて変わります。

## 4. 変数

部品に変数を結び付けると、画面と変数の値がいつも同じになります。

```powershell
$root = New-Tk -Title '注文'
$count = New-TkIntVar 1
$gift = New-TkBooleanVar $false
$size = New-TkStringVar 'M'
$total = New-TkStringVar

$update = { $total.Value = "$($count.Value * 500 + $(if ($gift.Value) { 200 } else { 0 })) 円" }
foreach ($variable in $count, $gift) { $variable.TraceAdd('write', $update) }

New-TtkScale $root -From 1 -To 10 -Variable $count -Length 240 | Set-TkPack -PadX 24 -PadY @(16, 4)
New-TtkLabel $root -TextVariable $count | Set-TkPack
New-TtkCheckbutton $root -Text 'ギフト包装 (200 円)' -Variable $gift | Set-TkPack -PadY 8
foreach ($item in 'S', 'M', 'L') {
    New-TtkRadiobutton $root -Text $item -Value $item -Variable $size | Set-TkPack
}
New-TtkLabel $root -TextVariable $total | Set-TkPack -PadY @(8, 16)

& $update
Start-TkMainLoop $root
"個数: $($count.Value)、サイズ: $($size.Value)"
```

| 関数 | `.Value` の型 |
|---|---|
| `New-TkStringVar` | 文字列 |
| `New-TkIntVar` | 整数 |
| `New-TkDoubleVar` | 小数 |
| `New-TkBooleanVar` | `$true` / `$false` |

- 文字を表示する部品と入力欄は `-TextVariable`、チェックボックスやつまみなどは `-Variable` に渡します。
- `TraceAdd('write', { ... })` を使うと、値が変わるたびに処理を実行できます。
- 値は、ウィンドウを閉じた後も読み取れます。
- 数値の変数を入力欄に結び付けると、数字以外が入力されている間、`.Value` は `$null` になります。入力欄には `New-TkStringVar` を使い、自分で確認するのが安全です。

## 5. 操作への応答

### ボタンを押したとき

`-Command` にスクリプトブロックを渡します。その中では、`$this` が押された部品を表します。

```powershell
New-TtkButton $root -Text '1 回だけ' -Command { $this.State('disabled') } | Set-TkPack
```

### キーボードやマウスの操作

`Bind()` に、イベント名とスクリプトブロックを渡します。`$_` にイベントの内容が入ります。

```powershell
$root.Bind('<Control-s>', { Write-Host '保存' })
$root.Bind('<Motion>', { $root.Title("X=$($_.X) Y=$($_.Y)") })
$root.Bind('<Key>', { Write-Host "キー: $($_.KeySym)" })
```

| イベント | 発生するとき |
|---|---|
| `<Button-1>`、`<Double-Button-1>` | 左クリック、ダブルクリック |
| `<Button-3>` | 右クリック (macOS では `<Button-2>`) |
| `<B1-Motion>`、`<ButtonRelease-1>` | 左ボタンを押したまま移動、離す |
| `<MouseWheel>` | ホイールを回す (Linux では `<Button-4>` と `<Button-5>`) |
| `<Return>`、`<Escape>`、`<F5>` | 各キーを押す |
| `<Control-s>`、`<Control-S>` | Ctrl+S、Ctrl+Shift+S |
| `<KeyRelease>` | キーを離す。入力後の内容を調べるときに使う |
| `<FocusIn>`、`<FocusOut>` | 入力欄に入る、離れる |
| `<Configure>` | 大きさや位置が変わる |
| `<<ComboboxSelected>>` | Combobox で項目を選ぶ |
| `<<ListboxSelect>>`、`<<TreeviewSelect>>` | 選択が変わる |
| `<<NotebookTabChanged>>` | タブを切り替える |

`$_` では、`X`、`Y` (部品の中の位置)、`XRoot`、`YRoot` (画面上の位置)、`KeySym` (キーの名前)、`Char` (入力された文字)、`Delta` (ホイールの量)、`Control`、`Shift`、`Alt`、`Widget` などを使えます。

ウィンドウに `Bind` すると、その中のすべての部品での操作に反応します。

部品が元々持っている動作を止めるには、最後に `'break'` を返します。次の例では、Enter キーを押しても改行されません。

```powershell
$message = New-TkText $root -Height 3 | Set-TkPack -PassThru
$message.Bind('<Return>', { Write-Host "送信: $($message.Get())"; $message.Clear(); 'break' })
```

### 入力できる文字の制限

`-ValidateCommand` が `$false` を返すと、その入力は取り消されます。`$_.NewValue` は、入力を受け付けた場合の内容です。

```powershell
New-TtkEntry $root -Validate key -ValidateCommand { $_.NewValue -match '^\d{0,4}$' } | Set-TkPack
```

### 変数の注意点

スクリプトブロックの中から外側の変数は読めますが、**代入しても外側には反映されません**。値を残すには、次のどれかを使います。

```powershell
$clicks = New-TkIntVar 0      # 画面にも表示する値に向く
$state = @{ Clicks = 0 }      # 画面に出さない値に向く
$script:clicksTotal = 0       # スクリプト全体で使う値に向く

New-TtkButton $root -Text '数える' -Command {
    $clicks.Value++
    $state.Clicks++
    $script:clicksTotal++
} | Set-TkPack
```

繰り返しの中で作るスクリプトブロックには、`.GetNewClosure()` を付けます。付けないと、すべてのボタンが最後の値を使います。

```powershell
foreach ($color in 'red', 'green', 'blue') {
    New-TtkButton $root -Text $color -Command { Write-Host $color }.GetNewClosure() | Set-TkPack
}
```

## 6. ウィジェット別の使い方

### Combobox

```powershell
$box = New-TtkCombobox $root -Values @('東京', '大阪', '福岡') -State readonly | Set-TkPack -PassThru
$box.Current(0)                                                    # 番号で選ぶ
$box.Bind('<<ComboboxSelected>>', { Write-Host "選択: $($box.Get())" })
$box['values'] = @('札幌', '仙台')                                 # 選択肢を入れ替える
```

`-State readonly` を付けると、一覧にない値を入力できなくなります。

### Text

位置は `'行.列'` の文字列で表します。行は 1 から、列は 0 から数えます。**必ず引用符で囲んでください。** `'end'` は末尾、`'insert'` はカーソルの位置です。

```powershell
$log = New-TkText $root -Width 50 -Height 6 -Undo $true | Set-TkPack -PassThru
$log.TagConfigure('error', @{ foreground = 'red' })

$log.Insert('end', "処理を始めました`n")
$log.Insert('end', "ファイルが見つかりません`n", 'error')   # タグを付けて色を変える
$log.See('end')                                             # 末尾までスクロールする

$log.Get()                    # 全文
$log.Get('1.0', '1.end')      # 1 行目
$log.Search('ファイル', '1.0')   # 見つかった位置。なければ $null
```

### Listbox

```powershell
$list = New-TkListbox $root -Height 5 -SelectMode extended | Set-TkPack -PassThru
$list.Insert('end', @('りんご', 'みかん', 'ぶどう'))
$list.Bind('<<ListboxSelect>>', {
    $selected = $list.CurSelection() | ForEach-Object { $list.Get($_) }
    Write-Host "選択: $($selected -join ', ')"
})
```

`-SelectMode extended` を付けると、Ctrl キーや Shift キーで複数選べます。

### Treeview (表)

```powershell
$root = New-Tk -Title '在庫'
$items = @(
    [pscustomobject]@{ Name = 'ノート'; Stock = 24; Price = 180 }
    [pscustomobject]@{ Name = 'ボールペン'; Stock = 8; Price = 120 }
    [pscustomobject]@{ Name = '消しゴム'; Stock = 0; Price = 90 }
)

$tree = New-TtkTreeview $root -Columns @('Name', 'Stock', 'Price') -Show headings -Height 6 |
    Set-TkPack -Fill both -Expand -PadX 12 -PadY 12 -PassThru
$tree.Heading('Name', @{ text = '商品'; anchor = 'w' })
$tree.Heading('Stock', @{ text = '在庫数'; anchor = 'e' })
$tree.Heading('Price', @{ text = '価格'; anchor = 'e' })
$tree.Column('Name', @{ width = 180 })
$tree.Column('Stock', @{ width = 90; anchor = 'e' })
$tree.Column('Price', @{ width = 90; anchor = 'e' })
$tree.TagConfigure('empty', @{ foreground = 'red' })

$byId = @{}   # 行の ID から元のオブジェクトを引けるようにする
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

![商品、在庫数、価格の表](images/ja/table.png)

- すべての行を消すには `$tree.Delete($tree.Children())` を使います。
- 1 つのセルは `$tree.Set($id, 'Stock')` で読み、`$tree.Set($id, 'Stock', 10)` で書きます。読み取った値は文字列です。
- `Insert()` の最初の引数に親の行の ID を渡すと、ツリーになります。このとき `-Show` は `'tree headings'` にし、項目名は `text` で指定します。
- 絞り込みと並べ替えの例は [05-ProcessViewer.ps1](../examples/05-ProcessViewer.ps1) にあります。
- コマンドの結果を表で見るだけなら、[`Out-TkGridView`](#オブジェクトを表で見る選ぶ) が簡単です。

### Canvas

座標は左上が (0, 0) です。座標を並べ、最後に Hashtable でオプションを指定します。戻り値は図形の ID です。

```powershell
$root = New-Tk -Title '売り上げ'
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

![4 本の棒グラフ](images/ja/canvas.png)

描いた図形は ID で操作します。

```powershell
$canvas = New-TkCanvas $root -Width 200 -Height 100 | Set-TkPack -PassThru
$ball = $canvas.CreateOval(10, 10, 40, 40, @{ fill = 'orange' })
$canvas.Move($ball, 20, 0)                            # 右へ 20 動かす
$canvas.ItemConfigure($ball, @{ fill = 'red' })       # 色を変える
$canvas.TagBind($ball, '<Button-1>', { Write-Host 'クリックされました' })
$canvas.Delete($ball)                                 # 消す。'all' ならすべて消す
```

マウスで描く例は [04-Paint.ps1](../examples/04-Paint.ps1) にあります。

### Notebook (タブ)

```powershell
$tabs = New-TtkNotebook $root | Set-TkPack -Fill both -Expand -PassThru
foreach ($title in '全般', '詳細') {
    $page = New-TtkFrame $tabs -Padding 12
    New-TtkLabel $page -Text "$title の設定" | Set-TkPack
    $tabs.Add($page, @{ text = $title })
}
```

タブの中身は `Set-TkPack` などで配置せず、`Add()` に渡します。

## 7. メニュー

```powershell
$root = New-Tk -Title 'メニュー' -Geometry '360x200'
$wrap = New-TkBooleanVar $true
$open = { Write-Host '開く' }

$bar = New-TkMenu $root
$file = New-TkMenu $bar
$bar.AddCascade(@{ label = 'ファイル'; menu = $file })
$file.AddCommand(@{ label = '開く...'; accelerator = 'Ctrl+O'; command = $open })
$file.AddCheckbutton(@{ label = '折り返し'; variable = $wrap })
$file.AddSeparator()
$file.AddCommand(@{ label = '終了'; command = { $root.Destroy() } })
$root['menu'] = $bar

# accelerator は表示だけなので、キー操作は別に登録する
$root.Bind('<Control-o>', $open)

# 右クリックメニュー
$context = New-TkMenu $root
$context.AddCommand(@{ label = 'コピー'; command = { Write-Host 'コピー' } })
$root.Bind('<Button-3>', { $context.Popup($_.XRoot, $_.YRoot) })

Start-TkMainLoop $root
```

項目を後から変えるには、0 から始まる番号を使って `$file.EntryConfigure(0, @{ state = 'disabled' })` のようにします。

## 8. ダイアログ

| 関数 | 戻り値 |
|---|---|
| `Show-TkMessageBox` | 押したボタン (`'yes'`、`'cancel'` など)。OK だけの場合はなし |
| `Show-TkInputDialog` | 入力した文字列 |
| `Show-TkOpenFileDialog` | ファイルのパス。`-Multiple` を付けると複数 |
| `Show-TkSaveFileDialog` | 保存先のパス |
| `Show-TkDirectoryDialog` | フォルダーのパス |
| `Show-TkColorDialog` | `'#1f6feb'` 形式の色 |
| `Out-TkGridView -PassThru` | 表で選んだオブジェクト ([説明](#オブジェクトを表で見る選ぶ)) |

ダイアログを取り消すと、何も返しません (`Show-TkMessageBox` では `'cancel'` を返します)。`if` で確認してから使ってください。

```powershell
if ((Show-TkMessageBox '削除しますか?' -Title '確認' -Type yesno -Icon warning) -eq 'yes') {
    Write-Host '削除します'
}

$types = [ordered]@{ 'テキスト' = '*.txt', '*.log'; 'すべてのファイル' = '*.*' }
$path = Show-TkOpenFileDialog -Title 'ファイルを選択' -FileType $types
if ($path) { Get-Content -LiteralPath $path -TotalCount 5 }
```

ダイアログは、`New-Tk` を呼ばなくても単独で使えます。普通のスクリプトで、ファイルを選んでもらうときにも便利です。

### オブジェクトを表で見る、選ぶ

`Out-TkGridView` は、コマンドの結果を表に表示します。Windows の `Out-GridView` と同じように使え、Linux と macOS でも動きます。

```powershell
# 見るだけ。ウィンドウを開いたまま次の行に進む
Get-Process | Out-TkGridView

# 選んでもらう。ウィンドウが閉じるまで待つ
$files = Get-ChildItem -File | Out-TkGridView -Title 'ファイルを選んでください' -PassThru
foreach ($file in $files) { Write-Host "$($file.Name): $($file.Length) バイト" }
```

![ファイルの一覧を「log」で絞り込み、2 件を選んだ表](images/ja/grid.png)

`-PassThru` を付けると OK ボタンが現れ、選んだオブジェクトがそのまま返ります。1 つだけ選んでもらうには `-OutputMode Single` を使います。

| 操作 | 方法 |
|---|---|
| 絞り込む | 上の欄に単語を入力します。空白で区切ると、すべてを含む行だけが残ります。 |
| 1 つの列だけで絞り込む | `Name:log` のように、列名とコロンを付けます。 |
| 空白を含む語句で絞り込む | `"access log"` のように引用符で囲みます。 |
| 並べ替える | 列の見出しをクリックします。もう一度クリックすると逆順になります。 |
| 列を選ぶ、行をコピーする | 表を右クリックします。Ctrl+C でもコピーでき、表計算ソフトに貼り付けられます。 |

- 表示する列は `Format-Table` と同じです。ほかの列を見るには、`Select-Object Name, Path` のように先に選びます。
- スクリプトの最後で見るだけの表を出すときは、`-Wait` を付けてください。付けないと、スクリプトの終了と同時に閉じることがあります。
- 表は、すべてのオブジェクトが届いてから表示されます。

## 9. ウィンドウ

### 大きさと位置

```powershell
$root.Geometry('640x400')            # 大きさ。'640x400+100+50' なら位置も指定
$root.MinSize(320, 200)              # これより小さくできないようにする
$root.Resizable($true, $false)       # 横だけ変えられるようにする
$root.Center()                       # 画面の中央に移動する
$root.Attributes('topmost', $true)   # 常に手前に表示する
```

### 閉じる前に確認する

`WM_DELETE_WINDOW` に登録した処理は、閉じるボタンを押したときに、閉じる代わりに実行されます。閉じるには `Destroy()` を呼びます。

```powershell
$root.Protocol('WM_DELETE_WINDOW', {
    if ((Show-TkMessageBox '終了しますか?' -Type okcancel) -eq 'ok') { $root.Destroy() }
})
```

### 2 つ目のウィンドウを開いて、結果を受け取る

2 つ目以降のウィンドウは `New-TkToplevel` で作ります。`GrabSet()` でほかのウィンドウを操作できなくし、`WaitWindow()` で閉じるまで待ちます。

```powershell
$root = New-Tk -Title 'タスク'
$tasks = New-TkListbox $root -Width 40 -Height 6 | Set-TkPack -PadX 12 -PadY 12 -PassThru

function Show-TaskDialog($Parent) {
    $result = @{ Name = $null }
    $dialog = New-TkToplevel $Parent
    $dialog.Title('タスクを追加')
    $dialog.Transient($Parent)

    $entry = New-TtkEntry $dialog -Width 32 | Set-TkPack -PadX 16 -PadY @(16, 8) -PassThru
    New-TtkButton $dialog -Text '追加' -Command {
        $result.Name = $entry.Get()
        $dialog.Destroy()
    } | Set-TkPack -PadY @(0, 16)

    $dialog.Center()
    $entry.Focus()
    $dialog.GrabSet()
    $Parent.WaitWindow($dialog)
    $result.Name
}

New-TtkButton $root -Text '追加...' -Command {
    $name = Show-TaskDialog $root
    if ($name) { $tasks.Insert('end', $name) }
} | Set-TkPack -PadY @(0, 12)

Start-TkMainLoop $root
```

`WaitWindow()` を使わない場合、関数が終わると `$entry` などのローカル変数は使えなくなります。そのときは、ボタンの処理に `.GetNewClosure()` を付けてください。

## 10. 見た目

### テーマとスタイル

`New-Ttk` で始まる部品の見た目は、テーマとスタイルで変えます。

```powershell
$root = New-Tk -Title 'スタイル' -Theme clam
Set-TtkStyle 'TButton' -Option @{ padding = @(12, 6) }   # すべてのボタン
Set-TtkStyle 'Accent.TButton' -Option @{ background = '#1f6feb'; foreground = 'white' } -Map @{
    background = @('pressed', '#0b4fc4', 'active', '#3b82f6')
}

New-TtkButton $root -Text '通常' | Set-TkPack -Side left -PadX 16 -PadY 20
New-TtkButton $root -Text '強調' -Style 'Accent.TButton' | Set-TkPack -Side left -PadX @(0, 16)
Start-TkMainLoop $root
```

![通常のボタンと青いボタン](images/ja/style.png)

- スタイル名は、`TButton`、`TLabel`、`TEntry` のように `T` + 部品名です (表は `Treeview`)。`'Accent.TButton'` のように前に名前を付けると、`-Style` で指定した部品だけに適用されます。
- `-Map` は、状態ごとの設定です。上の例では、押している間 (`pressed`) とポインターを合わせたとき (`active`) の色を指定しています。
- **Windows の標準テーマ `vista` では、ボタンの背景色を変えられません。** 上の例のように `clam` を使ってください。
- 使えるテーマは `Get-TtkTheme -ListAvailable` で調べられます。

色は `'red'` のような名前か、`'#1f6feb'` の形式で指定します。

### フォント

```powershell
$heading = New-TkFont -Family 'Yu Gothic UI' -Size 16 -Weight bold
New-TtkLabel $root -Text '見出し' -Font $heading | Set-TkPack
New-TtkLabel $root -Text '1 か所だけ変える場合' -Font @('Yu Gothic UI', 12) | Set-TkPack

$heading.Configure(@{ size = 20 })                       # 使っている部品すべてに反映される
(Get-TkFont TkDefaultFont).Configure(@{ size = 11 })     # ラベルやボタンなどの標準のフォントを変える
```

入力欄と Text の標準のフォントは、それぞれ `TkTextFont` と `TkFixedFont` です。インストール済みのフォントは `Get-TkFont -ListFamily` で調べられます。

### 画像

```powershell
$logo = New-TkPhotoImage .\logo.png
New-TtkLabel $root -Image $logo | Set-TkPack
New-TtkButton $root -Image $logo -Text '開く' -Compound left | Set-TkPack   # 文字も表示する
$root.IconPhoto($logo)                                                       # ウィンドウのアイコン
```

PNG、GIF、PPM/PGM を読み込めます。JPEG には対応していません。`$logo.Subsample(2)` で 1/2、`$logo.Zoom(2)` で 2 倍の画像を作れます。

## 11. 時間のかかる処理

ボタンの処理が終わるまで、ウィンドウは操作に反応しません。数秒以上かかる処理は、次のどちらかの方法にします。

### 少しずつ、または定期的に実行する

`After()` は、指定した時間 (ミリ秒) が過ぎてから処理を 1 回実行します。最後に自分自身をもう一度登録すると、繰り返しになります。

```powershell
$root = New-Tk -Title '時計'
$now = New-TkStringVar
New-TtkLabel $root -TextVariable $now -Font @('Consolas', 28) | Set-TkPack -PadX 24 -PadY 16

$tick = {
    $now.Value = Get-Date -Format 'HH:mm:ss'
    $null = $root.After(1000, $tick)
}
& $tick
Start-TkMainLoop $root
```

### 別のスレッドで実行する

```powershell
$root = New-Tk -Title '集計'
$status = New-TkStringVar '「開始」を押してください'
New-TtkLabel $root -TextVariable $status -Width 36 | Set-TkPack -PadX 24 -PadY @(16, 8)
$task = @{ Shell = $null; Handle = $null }

# 0.1 秒ごとに、終わったかどうかを確認する
$check = {
    if (-not $task.Handle.IsCompleted) {
        $null = $root.After(100, $check)
        return
    }
    try { $status.Value = "結果: $($task.Shell.EndInvoke($task.Handle))" }
    catch { $status.Value = "失敗: $($_.Exception.Message)" }
    $task.Shell.Dispose()
    $start.State('!disabled')
}

$start = New-TtkButton $root -Text '開始' -Command {
    $start.State('disabled')
    $status.Value = '処理中...'
    $task.Shell = [powershell]::Create().AddScript({
        param($Limit)
        Start-Sleep -Seconds 1   # 時間のかかる処理の代わり
        (1..$Limit | Measure-Object -Sum).Sum
    }).AddArgument(100)
    $task.Handle = $task.Shell.BeginInvoke()
    & $check
} | Set-TkPack -PadY @(0, 16) -PassThru

Start-TkMainLoop $root
```

- 別のスレッドからは、外側の変数も関数も見えません。必要な値は `AddArgument()` で渡します。
- **別のスレッドから部品や `New-TkStringVar` の変数に触れないでください。** 画面の更新は、上の `$check` のように `After()` の中で行います。
- 進行状況の表示と中止のしかたは [06-BackgroundTask.ps1](../examples/06-BackgroundTask.ps1) にあります。

## 12. ツールとして使う

### 入力結果をスクリプトの出力にする

`Start-TkMainLoop` の後に書いたものが、スクリプトの出力になります。

```powershell
$root = New-Tk -Title '名前'
$name = New-TkStringVar
$state = @{ Accepted = $false }

New-TtkEntry $root -TextVariable $name -Width 28 | Set-TkPack -PadX 24 -PadY @(16, 8)
New-TtkButton $root -Text '決定' -Command { $state.Accepted = $true; $root.Destroy() } | Set-TkPack -PadY @(0, 16)
Start-TkMainLoop $root

if ($state.Accepted) { [pscustomobject]@{ Name = $name.Value } }
```

`Read-Name.ps1` として保存すると、`$user = .\Read-Name.ps1` のように結果を受け取れます。

### コンソールを隠して起動する (Windows)

ショートカットのリンク先に、次のように指定します。5.1 を使う場合は、`pwsh` を `powershell` に変えてください。

```text
pwsh -WindowStyle Hidden -File C:\Tools\MyTool.ps1
```

コンソールが見えないとエラーに気付けないので、エラーをダイアログで表示するようにしておきます。

```powershell
$root.ReportCallbackException = {
    Show-TkMessageBox $_.Exception.Message -Title 'エラー' -Icon error
}
```

この設定の対象は、ボタンや `Bind` などから実行した処理のエラーです。

## 困ったとき

| 症状 | 原因と対処 |
|---|---|
| 部品が表示されない | 配置していません。`Set-TkPack` などで配置してください。親の部品も同じです。 |
| ウィンドウがすぐ消える、固まる | `Start-TkMainLoop $root` がないか、時間のかかる処理をしています ([11 章](#11-時間のかかる処理))。 |
| `cannot use geometry manager grid inside ...` | 同じ親の中で pack と grid を混ぜています ([3 章](#3-配置))。 |
| 起動時にボタンの処理が実行される | `-Command (処理)` ではなく `-Command { 処理 }` と書きます。 |
| 変数に代入した値が残らない | スクリプトブロックの中での代入は外側に反映されません ([5 章](#変数の注意点))。 |
| 変数に入れた部品が `$null` になる | 配置する関数に `-PassThru` を付けてください。 |
| 処理の出力が表示されない | ボタンなどの処理の出力は捨てられます。`Write-Host` を使ってください。 |
| ボタンの色が変わらない | Windows の標準テーマでは変えられません ([10 章](#10-見た目))。 |
| 日本語が文字化けする | 5.1 では、スクリプトを「UTF-8 (BOM 付き)」で保存してください。 |

ボタンなどの処理でエラーが起きても、アプリは終了しません。エラーの内容と発生した行は、コンソールに表示されます。

## さらに調べる

```powershell
Get-Command -Module PSTkUI                 # 関数の一覧
Get-Help Show-TkOpenFileDialog -Full     # 関数の使い方
$root | Get-Member -MemberType Method    # 部品のメソッドの一覧
```

- 部品のオプションの意味は、[Tk のマニュアル](https://www.tcl-lang.org/man/tcl8.6/TkCmd/contents.htm) (英語) にあります。PSTkUI のパラメーター名は、Tk のオプション名と同じです。
- tkinter の情報も参考になります。書き換え方は [README の対応表](../README.ja.md#tkinter-との対応)を見てください。
- 専用のメソッドがない機能は、`$text.Call('yview', 'moveto', 0.5)` や `$root.Eval('Tcl のスクリプト')` で直接呼び出せます。
- 完成した例は [examples](../examples) フォルダーにあります。
