<#
.SYNOPSIS
    Adds a UTF-8 BOM to all scripts and C# sources (for developers).
.DESCRIPTION
    Windows PowerShell 5.1 reads files without a BOM as ANSI, which garbles non-ASCII text.
#>
$root = Split-Path $PSScriptRoot -Parent
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
Get-ChildItem -Path $root -Recurse -File -Include *.ps1, *.psm1, *.psd1, *.cs | ForEach-Object {
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { return }
    [IO.File]::WriteAllText($_.FullName, [Text.Encoding]::UTF8.GetString($bytes), $utf8Bom)
    "BOM added: $($_.FullName)"
}
