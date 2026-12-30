# Long-running work: run it on another thread and show the progress without freezing the window
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI')

$root = New-Tk -Title 'Background task'
$frame = New-TtkFrame $root -Padding 20 | Set-TkPack -Fill both -Expand -PassThru
$progress = New-TkDoubleVar 0
$message = New-TkStringVar 'Press Start'
New-TtkLabel $frame -TextVariable $message -Width 44 | Set-TkPack -Fill x
New-TtkProgressbar $frame -Variable $progress -Maximum 100 -Length 380 | Set-TkPack -Fill x -PadY 12
$start = New-TtkButton $frame -Text 'Start' | Set-TkPack -Side left -PassThru
$cancel = New-TtkButton $frame -Text 'Cancel' -State disabled | Set-TkPack -Side left -PadX 8 -PassThru

# Shared with the other thread. Never touch widgets directly from another thread.
$shared = [hashtable]::Synchronized(@{ Percent = 0; Cancel = $false })
$task = @{ Shell = $null; Handle = $null }

$work = {
    param($Shared)
    foreach ($i in 1..100) {
        if ($Shared.Cancel) { return 'Cancelled' }
        Start-Sleep -Milliseconds 40
        $Shared.Percent = $i
    }
    'Finished'
}

# Check the progress every 100 ms and update the window.
$poll = {
    $progress.Value = $shared.Percent
    if (-not $task.Handle.IsCompleted) {
        $message.Value = "Working... $($shared.Percent)%"
        $null = $root.After(100, $poll)
        return
    }
    $message.Value = "$($task.Shell.EndInvoke($task.Handle))"
    $task.Shell.Dispose()
    $task.Shell = $null
    $start.State('!disabled')
    $cancel.State('disabled')
}

$start.Configure(@{ command = {
            $shared.Percent = 0
            $shared.Cancel = $false
            $task.Shell = [powershell]::Create().AddScript($work).AddArgument($shared)
            $task.Handle = $task.Shell.BeginInvoke()
            $start.State('disabled')
            $cancel.State('!disabled')
            & $poll
        }
    })
$cancel.Configure(@{ command = { $shared.Cancel = $true } })

Start-TkMainLoop $root
$shared.Cancel = $true
