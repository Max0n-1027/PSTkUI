# Japanese translation of the help. The English text is the comment-based help in PSTkUI\Functions.
# Run tools\Update-Help.ps1 after editing. It reports missing and unknown entries.
@{
    # Used when a function has no translation of its own for a parameter.
    CommonParameter = @{
        Master           = '対象となるウィンドウのウィジェット。省略すると最初に作ったウィンドウになります。'
        Parent           = '親ウィンドウ。省略すると最初に作ったウィンドウになります。'
        Title            = 'タイトルバーの文字列。'
        InitialDirectory = '最初に表示するフォルダー。'
        InitialFile      = '最初に入力しておくファイル名。'
        FileType         = '選べるファイルの種類。順序を保つには [ordered] を付けます。'
        Value            = '初期値。'
        Widget           = '配置するウィジェット。'
        PadX             = '左右の外側の余白 (ピクセル)。@(左, 右) のように別々にも指定できます。'
        PadY             = '上下の外側の余白 (ピクセル)。@(上, 下) のように別々にも指定できます。'
        IPadX            = '左右の内側の余白 (ピクセル)。'
        IPadY            = '上下の内側の余白 (ピクセル)。'
        In               = '配置先の入れ物。既定は親ウィジェットです。'
        PassThru         = '配置したウィジェットを出力します。変数に入れるときに使います。'
    }

    # New-Tk* and New-Ttk* functions created from the template in Widget.ps1
    Widget          = @{
        Description = @'
作成しただけでは表示されません。Set-TkPack、Set-TkGrid、Set-TkPlace のいずれかで配置してください。
パラメーターは Tk のオプションと同じ名前です。詳しい意味は関連リンクの Tk マニュアル (英語) を参照してください。
'@
        Parameter   = @{
            Master = '親となるウィジェット。省略すると最初に作ったルートウィンドウになります。'
            Name   = 'ウィジェットの名前。省略すると自動で付きます。'
            Option = "オプションをまとめて指定する Hashtable。例: @{ text = 'OK'; width = 10 }"
        }
        Synopsis    = @{
            'New-TkButton'       = 'ボタンを作成します。'
            'New-TkCanvas'       = '図形や画像を描くキャンバスを作成します。'
            'New-TkCheckbutton'  = 'チェックボックスを作成します。'
            'New-TkEntry'        = '1 行の入力欄を作成します。'
            'New-TkFrame'        = '他のウィジェットをまとめる枠を作成します。'
            'New-TkLabel'        = '文字や画像を表示するラベルを作成します。'
            'New-TkLabelFrame'   = '見出し付きの枠を作成します。'
            'New-TkListbox'      = '一覧から選ぶリストボックスを作成します。'
            'New-TkMenu'         = 'メニューを作成します。メニューバーにするには $root.Configure(@{ menu = $menu }) とします。'
            'New-TkMenubutton'   = '押すとメニューが開くボタンを作成します。'
            'New-TkMessage'      = '自動で折り返す複数行の文字表示を作成します。'
            'New-TkPanedWindow'  = '境界をドラッグして大きさを変えられる領域を作成します。'
            'New-TkRadiobutton'  = 'ラジオボタンを作成します。'
            'New-TkScale'        = '数値を選ぶスライダーを作成します。'
            'New-TkScrollbar'    = 'スクロールバーを作成します。Connect-TkScrollbar で他のウィジェットとつなぎます。'
            'New-TkSpinbox'      = '上下ボタン付きの入力欄を作成します。'
            'New-TkText'         = '複数行のテキスト編集欄を作成します。'
            'New-TkToplevel'     = '2 つ目以降のウィンドウを作成します。配置は不要で、作成するとすぐ表示されます。'
            'New-TtkButton'      = 'テーマに沿った外観のボタンを作成します。'
            'New-TtkCheckbutton' = 'テーマに沿った外観のチェックボックスを作成します。'
            'New-TtkCombobox'    = '一覧から選べる入力欄 (コンボボックス) を作成します。'
            'New-TtkEntry'       = 'テーマに沿った外観の 1 行の入力欄を作成します。'
            'New-TtkFrame'       = 'テーマに沿った外観の枠を作成します。'
            'New-TtkLabel'       = 'テーマに沿った外観のラベルを作成します。'
            'New-TtkLabelFrame'  = 'テーマに沿った外観の見出し付きの枠を作成します。'
            'New-TtkMenubutton'  = 'テーマに沿った外観の、押すとメニューが開くボタンを作成します。'
            'New-TtkNotebook'    = 'タブで切り替える領域を作成します。'
            'New-TtkPanedWindow' = 'テーマに沿った外観の、境界をドラッグできる領域を作成します。'
            'New-TtkProgressbar' = '進行状況バーを作成します。'
            'New-TtkRadiobutton' = 'テーマに沿った外観のラジオボタンを作成します。'
            'New-TtkScale'       = 'テーマに沿った外観のスライダーを作成します。'
            'New-TtkScrollbar'   = 'テーマに沿った外観のスクロールバーを作成します。'
            'New-TtkSeparator'   = '区切り線を作成します。'
            'New-TtkSizegrip'    = 'ウィンドウの大きさを変えるためのつまみを作成します。'
            'New-TtkSpinbox'     = 'テーマに沿った外観の、上下ボタン付きの入力欄を作成します。'
            'New-TtkTreeview'    = '表や階層を表示する一覧を作成します。'
        }
    }

    Function        = @{
        'New-Tk'                 = @{
            Synopsis    = 'ルートウィンドウを作成します。tkinter の Tk() に相当します。'
            Description = @'
PSTkUI を使うスクリプトは、最初にこの関数でウィンドウを作り、
ウィジェットを配置してから Start-TkMainLoop で表示を始めます。
'@
            Parameter   = @{
                Geometry       = "大きさと位置。例: '400x300'、'400x300+100+50'"
                Theme          = 'ttk ウィジェットのテーマ。一覧は Get-TtkTheme -ListAvailable で確認できます。'
                NoDpiAwareness = '高 DPI への対応を無効にします (Windows のみ)。Windows が画面を拡大するため、文字は少しぼやけます。'
            }
            Example     = @(@'
$root = New-Tk -Title 'Hello' -Geometry '300x120'
New-TtkLabel $root -Text 'こんにちは' | Set-TkPack -PadY 20
New-TtkButton $root -Text '閉じる' -Command { $root.Destroy() } | Set-TkPack
Start-TkMainLoop $root
'@)
        }
        'Start-TkMainLoop'       = @{
            Synopsis    = 'ウィンドウを表示し、閉じられるまで操作を受け付けます。tkinter の mainloop() に相当します。'
            Description = 'ルートウィンドウが閉じられるか、$root.Quit() が呼ばれると終了します。Ctrl+C でも中断できます。'
            Parameter   = @{ Root = 'New-Tk で作ったウィンドウ。省略すると最初に作ったウィンドウになります。' }
        }
        'Set-TkPack'             = @{
            Synopsis    = 'ウィジェットを親の辺に沿って順番に詰めて配置します。tkinter の pack() に相当します。'
            Description = '呼び出した順に、親の残りの領域から場所を取っていきます。'
            Parameter   = @{
                Side   = '詰める側。既定は top (上) です。'
                Fill   = '割り当てられた領域いっぱいに広げる方向。'
                Expand = '余った領域を割り当てます。ウィジェット自体も広げるには -Fill と組み合わせます。'
                Anchor = '割り当てられた領域がウィジェットより大きいときに寄せる位置。'
                Before = '指定したウィジェットの前に配置します。'
                After  = '指定したウィジェットの後に配置します。'
            }
        }
        'Set-TkGrid'             = @{
            Synopsis    = 'ウィジェットを表のマス目に配置します。tkinter の grid() に相当します。'
            Description = 'ウィンドウに合わせて行や列を伸ばすには、親の GridRowConfigure / GridColumnConfigure で weight を設定します。'
            Parameter   = @{
                Row        = '行の番号 (0 から)。'
                Column     = '列の番号 (0 から)。'
                RowSpan    = 'またがる行の数。'
                ColumnSpan = 'またがる列の数。'
                Sticky     = "マス目のどの辺に付けるか。'ew' なら左右いっぱい、'nsew' なら全体に広がります。"
            }
            Example     = @(@'
New-TtkLabel $root -Text '名前' | Set-TkGrid 0 0 -Sticky w
$name = New-TtkEntry $root | Set-TkGrid 0 1 -Sticky ew -PassThru
$root.GridColumnConfigure(1, @{ weight = 1 })
'@)
        }
        'Set-TkPlace'            = @{
            Synopsis    = 'ウィジェットを座標で配置します。tkinter の place() に相当します。'
            Description = '位置と大きさは、ピクセル単位、親に対する割合、またはその組み合わせで指定できます。'
            Parameter   = @{
                X         = '横位置 (ピクセル)。'
                Y         = '縦位置 (ピクセル)。'
                RelX      = '親の幅を 1 としたときの横位置 (0 から 1)。'
                RelY      = '親の高さを 1 としたときの縦位置 (0 から 1)。'
                Width     = '幅 (ピクセル)。'
                Height    = '高さ (ピクセル)。'
                RelWidth  = '親の幅を 1 としたときの幅 (0 から 1)。'
                RelHeight = '親の高さを 1 としたときの高さ (0 から 1)。'
                Anchor    = '指定した位置に合わせる、ウィジェット側の点。既定は nw (左上) です。'
            }
            Example     = @('New-TtkButton $root -Text ''中央'' | Set-TkPlace -RelX 0.5 -RelY 0.5 -Anchor center')
        }
        'Connect-TkScrollbar'    = @{
            Synopsis    = 'スクロールバーと、Text、Listbox、Treeview、Canvas などをつなぎます。'
            Description = '縦か横かは、スクロールバーの -Orient から自動で判断します。'
            Parameter   = @{ Scrollbar = 'スクロールバー。'; Widget = 'スクロールさせるウィジェット。' }
        }
        'New-TkStringVar'        = @{
            Synopsis    = '文字列の変数を作成します。tkinter の StringVar に相当します。'
            Description = @'
ウィジェットの -TextVariable や -Variable に渡すと、変数と画面が連動します。
値は $var.Value で読み書きします。ウィンドウを閉じた後も最後の値を読み取れます。
'@
            Example     = @(@'
$name = New-TkStringVar '初期値'
New-TtkEntry $root -TextVariable $name | Set-TkPack
$name.Value = '新しい値'
'@)
        }
        'New-TkIntVar'           = @{
            Synopsis    = '整数の変数を作成します。tkinter の IntVar に相当します。'
            Description = '値が整数になる点を除き、New-TkStringVar と同じです。'
        }
        'New-TkDoubleVar'        = @{
            Synopsis    = '小数の変数を作成します。tkinter の DoubleVar に相当します。'
            Description = '値が小数になる点を除き、New-TkStringVar と同じです。'
        }
        'New-TkBooleanVar'       = @{
            Synopsis    = '真偽値の変数を作成します。tkinter の BooleanVar に相当します。'
            Description = '値が $true か $false になる点を除き、New-TkStringVar と同じです。'
            Example     = @(@'
$enabled = New-TkBooleanVar $true
New-TtkCheckbutton $root -Text '有効にする' -Variable $enabled | Set-TkPack
'@)
        }
        'New-TkPhotoImage'       = @{
            Synopsis    = '画像を読み込みます。tkinter の PhotoImage に相当します。'
            Description = @'
PNG、GIF、PPM/PGM に対応します。JPEG は Tk 8.6 が対応していないため読み込めません。
ウィジェットの -Image に渡して使います。
'@
            Parameter   = @{
                File   = '画像ファイルのパス。'
                Data   = '画像ファイルの内容。byte[] または Base64 文字列。'
                Width  = '空の画像を作るときの幅 (ピクセル)。'
                Height = '空の画像を作るときの高さ (ピクセル)。'
            }
        }
        'New-TkFont'             = @{
            Synopsis    = 'フォントを作成します。tkinter.font.Font に相当します。'
            Description = @'
作成したフォントをウィジェットの -Font に渡します。後から Configure で変えると、使用中の画面にも反映されます。
一度だけ使うなら、-Font @('Meiryo UI', 12, 'bold') のように配列でも指定できます。
'@
            Parameter   = @{
                Family     = 'フォントファミリー。'
                Size       = '大きさ (ポイント)。負の値にするとピクセル単位になります。'
                Weight     = '文字の太さ。'
                Slant      = '文字の傾き。'
                Underline  = '下線を引きます。'
                Overstrike = '取り消し線を引きます。'
                Name       = 'フォントの名前。省略すると自動で付きます。'
            }
            Example     = @(@'
$title = New-TkFont -Family 'Yu Gothic UI' -Size 18 -Weight bold
New-TkLabel $root -Text '見出し' -Font $title | Set-TkPack
'@)
        }
        'Get-TkFont'             = @{
            Synopsis    = '既存の名前付きフォントを取得します。'
            Description = 'TkDefaultFont の設定を変えると、ttk を含むほとんどのウィジェットの文字が変わります。'
            Parameter   = @{
                Name       = 'フォントの名前。'
                ListFamily = '使用できるフォントファミリーの一覧を返します。'
            }
            Example     = @('(Get-TkFont TkDefaultFont).Configure(@{ family = ''Meiryo UI''; size = 11 })')
        }
        'Set-TtkStyle'           = @{
            Synopsis    = 'ttk ウィジェットの外観を設定します。tkinter の ttk.Style に相当します。'
            Description = @'
'TButton' のような標準のスタイル名を指定すると、その種類のウィジェットすべてに反映されます。
'Big.TButton' のような名前にすると、-Style 'Big.TButton' を指定したウィジェットだけに反映されます。
Windows 標準の vista テーマでは、ボタンの背景色など一部の設定が効きません。色を変えたいときは clam テーマを使ってください。
'@
            Parameter   = @{
                Name   = 'スタイルの名前。'
                Option = '常に適用する設定。'
                Map    = '状態ごとの設定。@(状態, 値, 状態, 値, ...) の形で書き、先に書いたものが優先されます。'
            }
            Example     = @(@'
Set-TtkStyle 'Big.TButton' -Option @{ font = @('Meiryo UI', 14); padding = 10 }
New-TtkButton $root -Text '大きいボタン' -Style 'Big.TButton' | Set-TkPack
'@, @'
Set-TtkTheme clam
Set-TtkStyle 'TButton' -Map @{ background = @('pressed', 'navy', 'active', 'skyblue') }
'@)
        }
        'Get-TtkTheme'           = @{
            Synopsis    = '現在の ttk テーマの名前を返します。'
            Description = '-ListAvailable を付けると、代わりにすべてのテーマの名前を返します。'
            Parameter   = @{ ListAvailable = '使用できるすべてのテーマの名前を返します。' }
        }
        'Set-TtkTheme'           = @{
            Synopsis    = 'ttk ウィジェットのテーマを変更します。'
            Description = '既に作成したウィジェットにも反映されます。'
            Parameter   = @{ Name = 'テーマの名前。' }
        }
        'Show-TkMessageBox'      = @{
            Synopsis    = 'メッセージボックスを表示します。tkinter.messagebox に相当します。'
            Description = @'
押されたボタンの名前 ('ok'、'cancel'、'yes'、'no'、'retry'、'abort'、'ignore') を返します。
OK ボタンだけの場合 (-Type を省略した場合) は何も返しません。
ボタンの表示言語は、Windows と macOS では OS の設定に、Linux では PowerShell の表示言語に従います。
'@
            Parameter   = @{
                Message = '表示する文章。'
                Detail  = 'Message の下に表示する補足。'
                Type    = 'ボタンの組み合わせ。'
                Icon    = 'アイコン。'
                Default = '最初に選択されているボタン。'
            }
            Example     = @(
                'Show-TkMessageBox ''保存しました。'''
                'if ((Show-TkMessageBox ''削除しますか?'' -Type yesno -Icon warning) -eq ''yes'') { ''削除します'' }'
            )
        }
        'Show-TkOpenFileDialog'  = @{
            Synopsis    = 'ファイルを選ぶダイアログを表示し、選ばれたパスを返します。tkinter.filedialog の askopenfilename に相当します。'
            Description = 'キャンセルされた場合は何も返しません。'
            Parameter   = @{ Multiple = '複数のファイルを選べるようにします。' }
            Example     = @('$path = Show-TkOpenFileDialog -FileType ([ordered]@{ ''画像'' = ''*.png'', ''*.gif''; ''すべて'' = ''*.*'' })')
        }
        'Show-TkSaveFileDialog'  = @{
            Synopsis    = '保存先を選ぶダイアログを表示し、選ばれたパスを返します。tkinter.filedialog の asksaveasfilename に相当します。'
            Description = @'
キャンセルされた場合は何も返しません。
既にあるファイルを選ぶと、上書きしてよいかの確認が表示されます。
'@
            Parameter   = @{ DefaultExtension = "拡張子が入力されなかったときに付ける拡張子。例: '.txt'" }
            Example     = @('$path = Show-TkSaveFileDialog -DefaultExtension ''.txt'' -FileType @{ ''テキスト'' = ''*.txt'' }')
        }
        'Show-TkDirectoryDialog' = @{
            Synopsis    = 'フォルダーを選ぶダイアログを表示し、選ばれたパスを返します。tkinter.filedialog の askdirectory に相当します。'
            Description = 'キャンセルされた場合は何も返しません。'
            Parameter   = @{ MustExist = '実在するフォルダーだけを選べるようにします。' }
        }
        'Show-TkColorDialog'     = @{
            Synopsis    = '色を選ぶダイアログを表示し、''#rrggbb'' 形式で返します。tkinter.colorchooser の askcolor に相当します。'
            Description = 'キャンセルされた場合は何も返しません。'
            Parameter   = @{ InitialColor = '最初に選択しておく色。' }
        }
        'Show-TkInputDialog'     = @{
            Synopsis    = '1 行の文字列を入力するダイアログを表示します。tkinter.simpledialog の askstring に相当します。'
            Description = @'
入力された文字列を返します。キャンセルされた場合は何も返しません。
ボタンと既定の題名は、PowerShell の表示言語に従います。
'@
            Parameter   = @{
                Prompt  = '入力欄の上に表示する文章。'
                Default = '最初に入力しておく文字列。'
                Mask    = '入力した文字を隠します。'
            }
            Example     = @('$name = Show-TkInputDialog ''名前を入力してください''')
        }
        'Out-TkGridView'         = @{
            Synopsis    = 'オブジェクトを、絞り込みと並べ替えができる表に表示します。Out-GridView に相当し、すべての環境で使えます。'
            Description = @'
表示する列は Format-Table と同じです。ウィンドウは、すべてのオブジェクトが届いてから表示されます。
既定では、ウィンドウを開いたまま次の処理に進みます。PowerShell を終了するとウィンドウも閉じます。
-PassThru、-OutputMode、-Wait のいずれかを付けると、ウィンドウが閉じられるまで待ちます。
絞り込みの欄に単語を入力すると、すべての単語を含む行だけが残ります。'Name:power' のように書くと Name 列だけを探し、
引用符で囲むと空白を含む語句を探せます。列の見出しをクリックすると、その列で並べ替えます。
表を右クリックすると、行のコピーと、表示する列の選択ができます。コピーした行は表計算ソフトに貼り付けられます。
'@
            Parameter   = @{
                InputObject = '表示するオブジェクト。通常はパイプラインから渡します。'
                Title       = 'タイトルバーの文字列。既定は、実行したコマンドラインです。'
                Wait        = 'ウィンドウが閉じられるまで待ちます。スクリプトの最後で使うと、終了と同時に閉じるのを防げます。'
                OutputMode  = 'Single と Multiple では OK ボタンが付き、選んだオブジェクトを返します。None では表示だけを行います。'
                PassThru    = '選んだオブジェクトを返します。-OutputMode Multiple と同じです。'
                Parent      = '待つときの親ウィンドウ。省略すると最初に作ったウィンドウになります。'
            }
            Example     = @(
                'Get-Process | Out-TkGridView'
                'Get-Service | Out-TkGridView -Title ''再起動するサービス'' -PassThru | Restart-Service'
                '$file = Get-ChildItem *.log | Out-TkGridView -OutputMode Single'
            )
        }
    }
}
