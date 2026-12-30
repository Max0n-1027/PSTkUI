# Paint: canvas and mouse events
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI')

$root = New-Tk -Title 'Paint' -Geometry '800x560'
$pen = @{ Color = '#1f6feb'; X = 0; Y = 0 }
$width = New-TkDoubleVar 6

$bar = New-TtkFrame $root -Padding 8 | Set-TkPack -Fill x -PassThru
foreach ($color in '#24292f', '#cf222e', '#1f6feb', '#1a7f37', '#bf8700') {
    New-TkButton $bar -Background $color -ActiveBackground $color -Width 3 -Relief flat -Cursor hand2 `
        -Command { $pen.Color = $color }.GetNewClosure() | Set-TkPack -Side left -PadX 3
}
New-TtkButton $bar -Text 'More colors...' -Command {
    $chosen = Show-TkColorDialog -InitialColor $pen.Color
    if ($chosen) { $pen.Color = $chosen }
} | Set-TkPack -Side left -PadX 8
New-TtkLabel $bar -Text 'Width' | Set-TkPack -Side left -PadX @(12, 4)
New-TtkScale $bar -From 1 -To 40 -Variable $width | Set-TkPack -Side left
New-TtkButton $bar -Text 'Clear' -Command { $canvas.Delete('all') } | Set-TkPack -Side right

$canvas = New-TkCanvas $root -Background white -HighlightThickness 0 -Cursor crosshair | Set-TkPack -Fill both -Expand -PassThru
$canvas.Bind('<Button-1>', { $pen.X = $_.X; $pen.Y = $_.Y })
$canvas.Bind('<B1-Motion>', {
        $null = $canvas.CreateLine($pen.X, $pen.Y, $_.X, $_.Y, @{ fill = $pen.Color; width = $width.Value; capstyle = 'round' })
        $pen.X = $_.X
        $pen.Y = $_.Y
    })
$null = $canvas.CreateText(20, 20, @{ text = 'Drag to draw'; anchor = 'nw'; fill = '#6e7781' })

Start-TkMainLoop $root
