# Localized messages and help
. (Join-Path $PSScriptRoot 'TestHelper.ps1')

$moduleRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\PSTkUI')).Path
$japanese = '[\u3040-\u30FF\u4E00-\u9FFF]'

function Set-UICulture([string]$Name) { [Threading.Thread]::CurrentThread.CurrentUICulture = $Name }

function Get-MessageTable([string]$Culture) {
    Import-LocalizedData -BindingVariable table -BaseDirectory $moduleRoot -FileName PSTkUI.Messages.psd1 -UICulture $Culture
    $table
}

Test-Case 'All languages have the same messages and placeholders' {
    $english = Get-MessageTable en-US
    $translated = Get-MessageTable ja-JP
    Assert-Equal ($translated.Keys | Sort-Object) ($english.Keys | Sort-Object)
    foreach ($key in $english.Keys) {
        $expected = [regex]::Matches($english[$key], '\{\d\}') | ForEach-Object Value | Sort-Object
        $actual = [regex]::Matches($translated[$key], '\{\d\}') | ForEach-Object Value | Sort-Object
        Assert-Equal $actual $expected
        Assert-True ($english[$key] -notmatch '[^\x00-\x7F]') "$key is not English"
    }
}

Test-Case 'The messages in the source and in the language files match' {
    $used = Get-ChildItem -Path $moduleRoot -Recurse -File -Include *.ps1, *.psm1, *.cs | ForEach-Object {
        [regex]::Matches([IO.File]::ReadAllText($_.FullName), 'Messages\]?(?:::|\.)Get\([''"](\w+)[''"]') | ForEach-Object { $_.Groups[1].Value }
    }
    Assert-Equal ($used | Sort-Object -Unique) ((Get-MessageTable en-US).Keys | Sort-Object)
}

Test-Case 'Messages follow the display language and fall back to English' {
    $english = (Get-MessageTable en-US).NoRootWindow
    $translated = (Get-MessageTable ja-JP).NoRootWindow
    try {
        foreach ($case in @('ja-JP', $translated), @('ja', $translated), @('en-US', $english), @('en-GB', $english), @('fr-FR', $english), @('', $english)) {
            Set-UICulture $case[0]
            Assert-Equal ([PSTkUI.Messages]::Get('NoRootWindow')) $case[1]
            Assert-Throws { New-TkLabel } ([regex]::Escape($case[1]))
        }
        Set-UICulture 'ja-JP'
        Assert-Equal ([PSTkUI.Messages]::Get('FontNotFound', 'X')) ((Get-MessageTable ja-JP).FontNotFound -f 'X')
    }
    finally { Set-UICulture 'en-US' }
}

Test-Case 'The input dialog is localized' {
    try {
        foreach ($culture in 'en-US', 'ja-JP') {
            Set-UICulture $culture
            $table = Get-MessageTable $culture
            $root = New-Tk
            $seen = @{}
            $null = $root.After(200, {
                    $window = $root.WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkToplevel] }
                    $seen.Title = $window.Title()
                    $seen.Buttons = $window.WinfoChildren()[0].WinfoChildren() | Where-Object { $_ -is [PSTkUI.TkButton] } | ForEach-Object { $_['text'] }
                    $window.Destroy()
                })
            $null = Show-TkInputDialog 'Name'
            Assert-Equal (@($seen.Title) + $seen.Buttons) @($table.InputDialogTitle, $table.ButtonOK, $table.ButtonCancel)
            $root.Destroy()
        }
    }
    finally { Set-UICulture 'en-US' }
}

Test-Case 'Dialogs that Tk draws itself are localized' {
    if ($onWindows) { return }
    try {
        foreach ($case in @('ja-JP', 'はい(Y)', 'キャンセル(C)'), @('en-US', 'Yes', 'Cancel')) {
            Set-UICulture $case[0]
            Start-TkDialogResponse 'Test' $case[1]
            Assert-Equal (Show-TkMessageBox 'x' 'Test' -Type yesno) 'yes'
            Start-TkDialogResponse 'Test' $case[2]
            Assert-Equal @(Show-TkSaveFileDialog -Title 'Test').Count 0
        }
    }
    finally { Set-UICulture 'en-US' }
}

# PowerShell caches help for the whole session, so each language needs its own process.
Test-Case 'Get-Help is available in every language and falls back to English' {
    foreach ($case in @('ja-JP', 59), @('en-US', 0), @('fr-FR', 0)) {
        $result = Invoke-NewProcess @"
[Threading.Thread]::CurrentThread.CurrentUICulture = '$($case[0])'
`$help = Get-Command -Module PSTkUI | ForEach-Object { Get-Help `$_.Name -Full }
@(`$help | Where-Object { `$_.Synopsis -and `$_.description -and `$_.syntax }).Count
@(`$help | Where-Object { `$_.Synopsis -match '$japanese' -and (`$_.description | Out-String) -match '$japanese' }).Count
"@
        Assert-Equal @($case[0], $result.Output) @($case[0], "59|$($case[1])")
    }
}

Test-Case 'The generated help is up to date and fully translated' {
    $folder = Join-Path ([IO.Path]::GetTempPath()) "pstkui-help-$PID"
    try {
        $null = & (Join-Path $PSScriptRoot '..\tools\Update-Help.ps1') -Destination $folder
        foreach ($culture in 'en-US', 'ja-JP') {
            $actual = [IO.File]::ReadAllText((Join-Path $moduleRoot "$culture\PSTkUI-help.xml"))
            $expected = [IO.File]::ReadAllText((Join-Path $folder "$culture\PSTkUI-help.xml"))
            Assert-True ($actual.Replace("`r`n", "`n") -ceq $expected) "$culture is outdated. Run tools\Update-Help.ps1."
        }
    }
    finally { if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse } }
}

Test-Case 'Only the Japanese files of the module contain non-ASCII characters' {
    foreach ($file in Get-ChildItem -Path $moduleRoot -Recurse -File -Include *.ps1, *.psm1, *.psd1, *.cs, *-help.xml) {
        if ($file.Directory.Name -eq 'ja-JP') { continue }
        Assert-True ([IO.File]::ReadAllText($file.FullName) -notmatch '[^\x00-\x7F]') $file.FullName
    }
}

Complete-Test
