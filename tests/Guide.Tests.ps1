# Runs all code in docs/guide.md and docs/guide.ja.md, and checks that both guides match
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

$docs = Join-Path (Split-Path $PSScriptRoot) 'docs'
$guides = [ordered]@{}
foreach ($file in 'guide.md', 'guide.ja.md') { $guides[$file] = [IO.File]::ReadAllText((Join-Path $docs $file)) -replace "`r", '' }

# Returns the PowerShell code blocks together with the title of their chapter.
function Get-GuideCode([string]$Text) {
    $chapter = ''
    foreach ($match in [regex]::Matches($Text, '(?ms)^## (?<title>[^\n]+)$|^```powershell\n(?<code>.*?)^```$')) {
        if ($match.Groups['title'].Success) { $chapter = $match.Groups['title'].Value; continue }
        [pscustomobject]@{ Chapter = $chapter; Code = $match.Groups['code'].Value }
    }
}

# Replaces the dialogs with functions that accept the same parameters but answer immediately.
$folder = Join-Path ([IO.Path]::GetTempPath()) "pstkui-guide-$PID"
$answers = @{
    'Show-TkMessageBox'      = { if ($Type -like 'yesno*') { 'yes' } elseif ($Type -ne 'ok') { 'ok' } }
    'Show-TkInputDialog'     = { 'answer' }
    'Show-TkOpenFileDialog'  = { Join-Path $folder 'log.txt' }
    'Show-TkSaveFileDialog'  = { Join-Path $folder 'new.txt' }
    'Show-TkDirectoryDialog' = { $folder }
    'Show-TkColorDialog'     = { '#1f6feb' }
    'Out-TkGridView'         = { if ($PassThru) { $InputObject } }
}
$shown = New-Object System.Collections.ArrayList
foreach ($name in $answers.Keys) {
    $metadata = New-Object System.Management.Automation.CommandMetadata (Get-Command $name)
    $parameters = [System.Management.Automation.ProxyCommand]::GetParamBlock($metadata)
    $binding = [System.Management.Automation.ProxyCommand]::GetCmdletBindingAttribute($metadata)
    Set-Item "function:script:Test$name" ([scriptblock]::Create("$binding param($parameters) `$null = `$shown.Add('$name'); $($answers[$name])"))
    Set-Alias $name "Test$name" -Scope Global
}

# What has to be true after all buttons of a window have been pressed, by the title of the window in both languages.
$expected = @{
    'Order|注文'       = { $total.Value -match '^\D*700' -and $size.Value -eq 'L' }
    'Stock|在庫'       = { $byId.Count -eq 3 -and $tree.Set($tree.Children()[2], 'Stock') -eq '0' }
    'Tasks|タスク'     = { $tasks.Size() -eq 1 }
    'Clock|時計'       = { $now.Value -match '^\d\d:\d\d:\d\d$' }
    'Calculation|集計' = { $status.Value -match '5050' }
}

function Get-VisibleButton($Widget) {
    foreach ($child in $Widget.WinfoChildren()) {
        if ($child -is [PSTkUI.TkButton] -and $child.WinfoViewable()) { $child }
        elseif ($child -isnot [PSTkUI.TkToplevel]) { Get-VisibleButton $child }
    }
}

function Invoke-AllButtons($Root) {
    # Answers the windows opened by the buttons, which may take a while to appear on a busy computer.
    $timer = @{}
    $answer = {
        foreach ($window in @($Root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkToplevel] })) {
            $window.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkEntry] } | ForEach-Object { $_.Set('answer') }
            Get-VisibleButton $window | ForEach-Object { $null = $_.Invoke() }
        }
        if ($Root.WinfoExists()) { $timer.Id = $Root.After(200, $answer) }
    }
    $timer.Id = $Root.After(400, $answer)
    $Root.Update()
    foreach ($button in @(Get-VisibleButton $Root)) { if ($Root.WinfoExists()) { $null = $button.Invoke() } }
    if ($Root.WinfoExists()) { $Root.AfterCancel($timer.Id) }
}

# Replaces Start-TkMainLoop to operate the window and close it.
function Invoke-GuideLoop($Root) {
    $guideErrors = Watch-CallbackError $Root
    $condition = $expected.GetEnumerator() | Where-Object { $_.Key.Split('|') -contains $Root.Title() } | ForEach-Object { $_.Value }
    $deadline = (Get-Date).AddSeconds(10)
    $finish = {
        if ($condition -and -not (& $condition) -and (Get-Date) -lt $deadline) { $null = $Root.After(50, $finish); return }
        if ($condition -and -not (& $condition)) { $null = $guideErrors.Add("unexpected state of the window '$($Root.Title())'") }
        $Root.Destroy()
    }
    $null = $Root.After(50, { Invoke-AllButtons $Root; if ($Root.WinfoExists()) { & $finish } })
    PSTkUI\Start-TkMainLoop $Root
    if ($guideErrors.Count) { throw "$($guideErrors[0]) $($guideErrors[0].InvocationInfo.PositionMessage)" }
}
Set-Alias Start-TkMainLoop Invoke-GuideLoop -Scope Global

# Blocks of a chapter share their variables, and continue with the window of the previous block if they do not create one.
function Invoke-GuideChapter($GuideBlocks) {
    $root = $null
    foreach ($guideBlock in $GuideBlocks) {
        if ($guideBlock.Code -match 'New-Tk ') { [PSTkUI.TkApp]::DestroyAll() }
        elseif (-not $root -or -not $root.WinfoExists()) { $root = New-Tk }
        if ($root -and $root.WinfoExists()) { $blockErrors = Watch-CallbackError $root }
        try {
            . ([scriptblock]::Create($guideBlock.Code)) 6>$null
            if ($root.WinfoExists()) { Invoke-AllButtons $root 6>$null }
            if ($blockErrors.Count) { throw $blockErrors[0] }
        }
        catch { throw "$_ $($_.InvocationInfo.PositionMessage)`n$($guideBlock.Code)" }
    }
}

# The guides import the module by name, as if it had been copied to a module folder.
$modulePath = $env:PSModulePath
$env:PSModulePath = (Split-Path $PSScriptRoot) + [IO.Path]::PathSeparator + $modulePath
$null = New-Item -ItemType Directory $folder
Push-Location $folder
try {
    'one', 'two' | Set-Content log.txt
    $owner = New-Tk
    (New-TkPhotoImage -Width 32 -Height 32).Write((Join-Path $folder 'logo.png'), 'png')
    $owner.Destroy()

    foreach ($file in $guides.Keys) {
        foreach ($chapter in Get-GuideCode $guides[$file] | Group-Object Chapter) {
            Test-Case "$file / $($chapter.Name)" { Invoke-GuideChapter $chapter.Group }
        }
    }
    Test-Case 'The dialogs in the guides were shown' {
        foreach ($name in 'Show-TkMessageBox', 'Show-TkOpenFileDialog', 'Out-TkGridView') { Assert-True ($shown -contains $name) $name }
    }
}
finally {
    Pop-Location
    $env:PSModulePath = $modulePath
    Remove-Item -LiteralPath $folder -Recurse
}

Test-Case 'Both guides contain the same code apart from strings and comments' {
    $codes = foreach ($text in $guides.Values) {
        , @(Get-GuideCode $text | ForEach-Object {
                $tokens = $parseErrors = $null
                $null = [System.Management.Automation.Language.Parser]::ParseInput($_.Code, [ref]$tokens, [ref]$parseErrors)
                Assert-Equal $parseErrors.Count 0
                ($tokens | Where-Object { 'Comment', 'NewLine', 'EndOfInput' -notcontains "$($_.Kind)" } |
                    ForEach-Object { if ("$($_.Kind)" -like '*String*') { "$($_.Kind)" } else { $_.Text } }) -join ' '
            })
    }
    Assert-Equal $codes[0].Count $codes[1].Count
    for ($i = 0; $i -lt $codes[0].Count; $i++) { Assert-Equal $codes[1][$i] $codes[0][$i] }
}

Test-Case 'All functions and links in the guides exist' {
    # Anchors as GitHub generates them from headings
    function Get-Anchor([string]$Text) {
        $body = [regex]::Replace(($Text -replace "`r", ''), '(?ms)^```.*?^```$', '')
        [regex]::Matches($body, '(?m)^#+ (.+)$') | ForEach-Object { ($_.Groups[1].Value.ToLowerInvariant() -replace '[^\p{L}\p{M}\p{N} _-]', '') -replace ' ', '-' }
    }
    foreach ($file in $guides.Keys) {
        foreach ($match in [regex]::Matches($guides[$file], '\b(New|Set|Get|Show|Start|Connect|Out)-(Tk|Ttk)\w+')) {
            Assert-True (Get-Command $match.Value -Module PSTkUI -ErrorAction SilentlyContinue) "$file : $($match.Value)"
        }
        foreach ($match in [regex]::Matches($guides[$file], '\]\((?!https?:)([^)#]*)#?([^)]*)\)')) {
            $target = if ($match.Groups[1].Value) { Join-Path $docs $match.Groups[1].Value } else { Join-Path $docs $file }
            Assert-True (Test-Path -LiteralPath $target) "$file : $($match.Value)"
            if ($match.Groups[2].Value) {
                Assert-True (@(Get-Anchor ([IO.File]::ReadAllText($target))) -ccontains $match.Groups[2].Value) "$file : $($match.Value)"
            }
        }
    }
}

Complete-Test
