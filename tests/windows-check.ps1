<#
  Tests every skills/*/scripts/check.ps1 on Windows PowerShell 5.1.
  For each script: encoding, syntax, step 1 (collect) and step 2 (PDF report).
  The PDF files go to -OutDir. They describe the computer the test ran on, so never share them from a real one.
  Exit code: 0 when every check passes, 1 when any fails.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutDir)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -ne 5) { throw 'Run this test with powershell.exe (Windows PowerShell 5.1), not pwsh.' }

$repo = Split-Path -Parent $PSScriptRoot
$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir).TrimEnd('\')   # a backslash before the closing quote breaks the path
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$work = Join-Path $env:TEMP "soulitek-windows-check-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:failed = 0

# GitHub shows an "::error" line on the pull request. It must be one line.
function Write-Failure([string]$File, [string]$Check, [string]$Reason) {
    $script:failed++
    $Reason = ($Reason -replace '\s+', ' ').Trim()
    if ($Reason.Length -gt 400) { $Reason = $Reason.Substring(0, 400) }
    Write-Host "::error file=$File::${Check}: $Reason"
}

# Runs a script the way the skills do, in the temporary folder, so no data folder lands in the repo.
function Invoke-Script([string]$Path, [string[]]$More = @()) {
    $outFile = Join-Path $work 'stdout.txt'
    $errFile = Join-Path $work 'stderr.txt'
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$Path`"") + $More
    $p = Start-Process -FilePath powershell.exe -ArgumentList $arguments -WorkingDirectory $work -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    $null = $p.Handle   # without this, ExitCode is empty after WaitForExit
    $done = $p.WaitForExit(300000)
    if (-not $done) { $p.Kill(); $p.WaitForExit() }
    $text = [IO.File]::ReadAllText($outFile)
    $json = $null
    try { $json = $text | ConvertFrom-Json } catch { }
    [pscustomobject]@{
        Ok     = $done -and $p.ExitCode -eq 0
        Reason = if ($done) { "exit code $($p.ExitCode). $([IO.File]::ReadAllText($errFile))" } else { 'no answer after 5 minutes' }
        Text   = $text
        Json   = $json
    }
}

function Test-Script([string]$Path, [string]$File) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 3 -or $bytes[0] -ne 0xEF -or $bytes[1] -ne 0xBB -or $bytes[2] -ne 0xBF) {
        Write-Failure $File 'Encoding' 'the file must be UTF-8 with BOM, or Windows PowerShell 5.1 breaks the Hebrew'
        return
    }

    $tokens = $null; $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors)
    if ($errors.Count) {
        Write-Failure $File 'Syntax' "line $($errors[0].Extent.StartLineNumber): $($errors[0].Message)"
        return
    }

    $collect = Invoke-Script $Path
    if (-not $collect.Ok) { Write-Failure $File 'Collect' $collect.Reason; return }
    if (-not $collect.Json.recommendationsFile) { Write-Failure $File 'Collect' 'the output is not JSON with a recommendationsFile value'; return }
    if ($collect.Text -match '\?{3,}') { Write-Failure $File 'Collect' 'the Hebrew in the output was lost and became question marks'; return }

    [IO.File]::WriteAllText($collect.Json.recommendationsFile, 'זו שורת בדיקה בעברית.', (New-Object Text.UTF8Encoding $true))
    $report = Invoke-Script $Path @('-Report', '-NoOpen', '-OutDir', "`"$OutDir`"")
    if (-not $report.Ok) { Write-Failure $File 'Report' $report.Reason; return }
    if ("$($report.Json.report)" -notlike '*.pdf' -or -not (Test-Path -LiteralPath $report.Json.report)) { Write-Failure $File 'Report' "no PDF file was made. The script gave: $($report.Json.report)"; return }
    $size = (Get-Item -LiteralPath $report.Json.report).Length
    if ($size -lt 20KB) { Write-Failure $File 'Report' "the PDF has only $size bytes, so it is probably empty"; return }
    if ($report.Json.recommendations -ne 1) { Write-Failure $File 'Report' "expected 1 recommendation in the report, got $($report.Json.recommendations)"; return }

    Write-Host "OK $File"
}

try {
    $scripts = @(Get-ChildItem -Path (Join-Path $repo 'skills\*\scripts\check.ps1'))
    if (-not $scripts) { Write-Failure 'skills' 'Find' 'no skills/*/scripts/check.ps1 file was found' }
    foreach ($s in $scripts) {
        Test-Script $s.FullName $s.FullName.Substring($repo.Length + 1).Replace('\', '/')
    }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "$($scripts.Count) scripts, $script:failed failed"
exit [int]($script:failed -gt 0)
