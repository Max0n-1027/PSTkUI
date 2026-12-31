# Small test helpers. No additional modules such as Pester are needed.
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\PSTkUI\PSTkUI.psd1') -Force
# Expected messages are in English, whatever the display language of Windows is.
[Threading.Thread]::CurrentThread.CurrentUICulture = 'en-US'
$onWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
# Get-Command and Get-Help search all folders in PATH. In WSL, those of Windows are so slow that tests would take too long.
if ($env:WSL_DISTRO_NAME) { $env:PATH = @($env:PATH -split ':' -notlike '/mnt/*') -join ':' }
$script:Passed = 0
$script:Failed = 0

function Test-Case([string]$Name, [scriptblock]$Body) {
    try {
        $null = & $Body
        "ok: $Name"
        $script:Passed++
    }
    catch {
        $script:Failed++
        "FAIL: $Name"
        "      $($_.Exception.Message)"
        "      $($_.InvocationInfo.PositionMessage -replace '\r?\n', "`n      ")"
    }
    finally { [PSTkUI.TkApp]::DestroyAll() }
}

function Assert-Equal($Actual, $Expected) {
    $a = @($Actual) -join '|'
    $e = @($Expected) -join '|'
    if ($a -cne $e) { throw "expected: [$e] actual: [$a]" }
}

function Assert-True($Condition, [string]$Message = 'the condition is false') {
    if (-not $Condition) { throw $Message }
}

function Assert-Throws([scriptblock]$Body, [string]$Pattern) {
    try { $null = & $Body }
    catch {
        if ($_.Exception.GetBaseException().Message -notmatch $Pattern) { throw "unexpected error: $($_.Exception.Message)" }
        return
    }
    throw 'no error was thrown'
}

# Handles events until Condition is true. On Linux, the window manager moves and resizes windows a little later.
function Wait-Condition($Window, [scriptblock]$Condition, [int]$Seconds = 5) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while (-not (& $Condition)) {
        if ((Get-Date) -gt $deadline) { return $false }
        Start-Sleep -Milliseconds 20
        $Window.Update()
    }
    $true
}

# Collects callback errors in a list instead of printing them.
function Watch-CallbackError($Root) {
    $list = New-Object System.Collections.ArrayList
    $Root.ReportCallbackException = { $null = $list.Add($_) }.GetNewClosure()
    , $list
}

# Runs a script in a new process and returns its exit code and output.
function Invoke-NewProcess([string]$Script) {
    $engine = (Get-Process -Id $PID).Path
    $manifest = Join-Path $PSScriptRoot '..\PSTkUI\PSTkUI.psd1'
    $path = Join-Path ([IO.Path]::GetTempPath()) "pstkui-$PID-$([guid]::NewGuid().ToString('N')).ps1"
    [IO.File]::WriteAllText($path, "Import-Module '$manifest'`r`n$Script", (New-Object Text.UTF8Encoding($true)))
    try {
        $output = & $engine -NoProfile -ExecutionPolicy Bypass -File $path
        [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output) -join '|' }
    }
    finally { Remove-Item -LiteralPath $path }
}

# Presses a button of a dialog that Tk draws itself (Linux). PowerShell events are handled while it is open.
function Start-TkDialogResponse([string]$Title, [string]$ButtonText) {
    $timer = New-Object System.Timers.Timer 150
    # Unregister-Event would wait forever in the action if further events were pending, so request them one by one.
    $timer.AutoReset = $false
    $null = Register-ObjectEvent $timer Elapsed -MessageData @($Title, $ButtonText) -Action {
        $app = [PSTkUI.TkApp]::Default
        if (-not $app) { $Sender.Start(); return }
        $null = $app.Eval(@'
proc pstkui_press {parent title text} {
    foreach w [winfo children $parent] {
        if {[winfo class $w] in {Button TButton} && [winfo viewable $w] && [$w cget -text] eq $text
            && [wm title [winfo toplevel $w]] eq $title} { after idle [list $w invoke]; return 1 }
        if {[pstkui_press $w $title $text]} { return 1 }
    }
    return 0
}
'@)
        if ($app.Call('pstkui_press', '.', $Event.MessageData[0], $Event.MessageData[1]) -eq '1') {
            Unregister-Event -SourceIdentifier $Event.SourceIdentifier
        }
        else { $Sender.Start() }
    }
    $timer.Start()
}

function Complete-Test {
    "$script:Passed passed, $script:Failed failed"
    exit ([int]($script:Failed -gt 0))
}
