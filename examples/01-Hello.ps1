# The smallest example: labels and a button
Import-Module (Join-Path $PSScriptRoot '..\PSTk')

$root = New-Tk -Title 'Hello PSTk' -Geometry '360x180'

$count = New-TkIntVar 0
New-TtkLabel $root -Text 'Number of clicks' | Set-TkPack -PadY @(24, 4)
New-TtkLabel $root -TextVariable $count -Font @('Segoe UI', 24) | Set-TkPack
New-TtkButton $root -Text 'Click' -Command { $count.Value++ } | Set-TkPack -PadY 8

Start-TkMainLoop $root
