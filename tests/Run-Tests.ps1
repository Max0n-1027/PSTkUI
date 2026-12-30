<#
.SYNOPSIS
    Runs all tests in parallel: on Windows PowerShell 5.1 and PowerShell 7, or only the latter on Linux and macOS.
.DESCRIPTION
    Some small windows appear during the tests and close by themselves.
.EXAMPLE
    .\tests\Run-Tests.ps1
#>
[CmdletBinding()]
param([string[]]$Engine = $(if ($env:OS -eq 'Windows_NT') { 'powershell', 'pwsh' } else { 'pwsh' }), [int]$TimeoutSeconds = 60, [switch]$Detailed)

$runs = foreach ($name in $Engine) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { Write-Warning "$name was not found and is skipped."; continue }
    foreach ($file in Get-ChildItem -Path $PSScriptRoot -Filter *.Tests.ps1) {
        $log = [IO.Path]::GetTempFileName()
        $process = Start-Process $name -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($file.FullName)`"" `
            -RedirectStandardOutput $log -RedirectStandardError "$log.err" -NoNewWindow -PassThru
        $null = $process.Handle   # Required to read the exit code later
        [pscustomobject]@{ Name = "$name / $($file.BaseName)"; Process = $process; Log = $log }
    }
}

$failed = $false
$deadline = (Get-Date).AddSeconds($TimeoutSeconds)
foreach ($run in $runs) {
    $remaining = [Math]::Max(0, [int]($deadline - (Get-Date)).TotalMilliseconds)
    if (-not $run.Process.WaitForExit($remaining)) { $run.Process.Kill(); $run.Process.WaitForExit() }
    $ok = $run.Process.ExitCode -eq 0
    if (-not $ok) { $failed = $true }
    '[{0}] {1}' -f $(if ($ok) { 'OK' } else { "NG exit code $($run.Process.ExitCode)" }), $run.Name
    $lines = @(Get-Content -LiteralPath $run.Log, "$($run.Log).err")
    # Show everything after a failure, to see how far the test got.
    if ($ok -and -not $Detailed) { $lines = $lines -notlike 'ok: *' }
    $lines | ForEach-Object { "    $_" }
    Remove-Item -LiteralPath $run.Log, "$($run.Log).err"
}
exit ([int]$failed)
