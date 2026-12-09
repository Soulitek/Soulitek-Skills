<#
  SouliTEK duplicate check.
  Reads data only. It never deletes, moves or renames a file.
  Step 1 (no switch): finds duplicate files (same content) in the user folders, saves the result in
                      .duplicate-check in the current folder and prints it as JSON.
  Step 2 (-Report):   builds the Hebrew PDF report, with the AI recommendations the agent wrote, and opens it.
  Created by SouliTEK - https://soulitek.co.il
#>
[CmdletBinding()]
param(
    [switch]$Report,
    [string]$OutDir = [Environment]::GetFolderPath('Desktop'),
    [switch]$NoOpen,
    # For testing only: scan these folders (comma separated) instead of the user folders.
    [string]$TestFolders,
    [double]$TimeLimitSec = 100
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# The agent writes the recommendations file here, and agents write freely only inside their working folder.
$stateDir = Join-Path (Get-Location).ProviderPath '.duplicate-check'
try { New-Item -ItemType Directory -Path $stateDir -Force -ErrorAction Stop | Out-Null }
catch { $stateDir = Join-Path $env:TEMP 'soulitek-duplicate-check' }
$dataFile = Join-Path $stateDir 'data.json'
$recsFile = Join-Path $stateDir 'recommendations.txt'
$csvFile  = Join-Path $stateDir 'duplicates.csv'
$utf8Bom  = New-Object Text.UTF8Encoding $true

# Keeps "OneDrive" and "2.4 GB" in left-to-right order inside Hebrew text (Unicode LRI ... PDI).
function Format-Ltr([string]$s) { "$([char]0x2066)$s$([char]0x2069)" }
function Format-Size([double]$b) {
    if ($b -ge 1GB) { '{0:0.0} GB' -f ($b / 1GB) } elseif ($b -ge 1MB) { '{0:0} MB' -f ($b / 1MB) } else { '{0:0} KB' -f ($b / 1KB) }
}

if (-not $Report) {
    # =====================================================================
    # Step 1: scan
    # =====================================================================
    $minSize   = 1MB      # smaller files waste little space and slow the scan
    $headBytes = 64KB     # first pass hashes only the start of each file
    $partial = $false

    # ---------- Access check ----------
    # Agent sandboxes (for example Codex on Windows) can block Windows system data (WMI/CIM).
    try { $null = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop }
    catch {
        [Console]::Error.WriteLine('SANDBOX_BLOCKED: access to Windows system data (WMI/CIM) was denied. Run the same command again outside the agent sandbox. Administrator rights are not needed for this.')
        exit 2
    }
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $device = "$("$($cs.Manufacturer)".Trim()) $("$($cs.Model)".Trim())".Trim()
    $windows = "$($os.Caption)" -replace '^Microsoft ', ''

    # ---------- Folders: the real paths, also when OneDrive moved them ----------
    $roots = New-Object System.Collections.Generic.List[object]
    if ($TestFolders) {
        foreach ($p in ($TestFolders -split ',')) { if ($p.Trim()) { $roots.Add([pscustomobject]@{ Label = (Split-Path -Leaf $p.Trim()); Path = $p.Trim() }) } }
    } else {
        $downloads = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
        $downloads = if ($downloads) { [Environment]::ExpandEnvironmentVariables($downloads) } else { Join-Path $env:USERPROFILE 'Downloads' }
        $known = [ordered]@{
            'שולחן העבודה' = [Environment]::GetFolderPath('Desktop')
            'מסמכים'       = [Environment]::GetFolderPath('MyDocuments')
            'הורדות'       = $downloads
            'תמונות'       = [Environment]::GetFolderPath('MyPictures')
            'וידאו'        = [Environment]::GetFolderPath('MyVideos')
            'מוזיקה'       = [Environment]::GetFolderPath('MyMusic')
        }
        foreach ($k in $known.Keys) { if ($known[$k]) { $roots.Add([pscustomobject]@{ Label = $k; Path = $known[$k] }) } }
    }
    # Drop missing folders, repeats, and folders inside another folder on the list (for example Pictures inside Documents).
    foreach ($r in $roots) { $r.Path = $r.Path.TrimEnd('\') }
    $roots = @($roots | Where-Object { Test-Path -LiteralPath $_.Path -PathType Container })
    $roots = @(for ($i = 0; $i -lt $roots.Count; $i++) {
        $me = $roots[$i]
        $inside = $false
        for ($k = 0; $k -lt $roots.Count; $k++) {
            if ($k -eq $i) { continue }
            $o = $roots[$k].Path
            if ($me.Path.StartsWith("$o\", [StringComparison]::OrdinalIgnoreCase)) { $inside = $true }
            elseif ($me.Path -ieq $o -and $k -lt $i) { $inside = $true }
        }
        if (-not $inside) { $me }
    })

    # ---------- Walk the folders ----------
    $clock = [Diagnostics.Stopwatch]::StartNew()   # the time limit covers the scan, not the system queries above
    $cloudOnly = 0x1000 -bor 0x40000 -bor 0x400000   # Offline, RecallOnOpen, RecallOnDataAccess
    $programDirs = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($d in 'node_modules', '.git', '.venv', 'venv', '__pycache__') { [void]$programDirs.Add($d) }
    $bySize = @{}             # size -> list of files
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $scanned = 0; $skippedCloud = 0; $skippedLocked = 0
    foreach ($root in $roots) {
        $stack = New-Object System.Collections.Generic.Stack[string]
        $stack.Push($root.Path)
        while ($stack.Count -gt 0) {
            # The walk gets 60% of the time, so the files it found are always compared.
            if ($clock.Elapsed.TotalSeconds -gt $TimeLimitSec * 0.6) { $partial = $true; break }
            $dir = $stack.Pop()
            try { $entries = @((New-Object IO.DirectoryInfo $dir).GetFileSystemInfos()) } catch { continue }
            foreach ($e in $entries) {
                $isReparse = ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
                if ($e -is [IO.DirectoryInfo]) {
                    # Junctions and symbolic links are skipped, so a link that points back up can't loop.
                    # OneDrive folders are reparse points too, and they are scanned.
                    if ($isReparse) {
                        $lt = $null
                        try { $lt = (Get-Item -LiteralPath $e.FullName -Force).LinkType } catch { }
                        if ($lt) { continue }
                    }
                    # Program folders: their copies are needed by the program, so they are not "duplicates" to delete.
                    if ($programDirs.Contains($e.Name)) { continue }
                    if ($e.Name -eq 'Modules' -and $e.Parent.Name -in 'PowerShell', 'WindowsPowerShell') { continue }
                    $stack.Push($e.FullName)
                    continue
                }
                $scanned++
                if (([int]$e.Attributes -band $cloudOnly) -ne 0) { $skippedCloud++; continue }   # reading it would download it
                if ($e.Length -lt $minSize) { continue }
                if (-not $seen.Add($e.FullName)) { continue }
                $f = [pscustomobject]@{ Full = $e.FullName; Size = $e.Length; Modified = $e.LastWriteTime; Root = $root }
                if (-not $bySize.ContainsKey($e.Length)) { $bySize[$e.Length] = New-Object System.Collections.Generic.List[object] }
                $bySize[$e.Length].Add($f)
            }
        }
        if ($partial) { break }
    }

    # ---------- Compare: same size, then the first 64KB, then the whole file ----------
    $sha = [Security.Cryptography.SHA256]::Create()
    function Get-Hash([string]$Path, [int]$Bytes) {
        # Bytes = 0: the whole file. The file is opened read only and other programs may keep using it.
        $fs = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete), 1MB)
        try {
            if ($Bytes -gt 0) {
                $buf = New-Object byte[] $Bytes
                $n = 0
                while ($n -lt $Bytes) { $got = $fs.Read($buf, $n, $Bytes - $n); if ($got -le 0) { break }; $n += $got }
                $h = $sha.ComputeHash($buf, 0, $n)
            } else {
                # 1MB at a time, so the time limit also stops a very big file.
                # A new hash object each time: in .NET Framework, ComputeHash fails on an object used with TransformBlock.
                $full = [Security.Cryptography.SHA256]::Create()
                try {
                    $buf = New-Object byte[] 1MB
                    while (($got = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
                        if ($clock.Elapsed.TotalSeconds -gt $TimeLimitSec) { throw (New-Object TimeoutException) }
                        [void]$full.TransformBlock($buf, 0, $got, $null, 0)
                    }
                    [void]$full.TransformFinalBlock($buf, 0, 0)
                    $h = $full.Hash
                } finally { $full.Dispose() }
            }
            [BitConverter]::ToString($h)
        } finally { $fs.Dispose() }
    }
    $locked = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    function Group-ByHash([object[]]$Files, [int]$Bytes) {
        $out = @{}
        foreach ($f in $Files) {
            if ($clock.Elapsed.TotalSeconds -gt $TimeLimitSec) { $script:partial = $true; break }
            try { $h = Get-Hash $f.Full $Bytes }
            catch [TimeoutException] { $script:partial = $true; break }
            catch { [void]$locked.Add($f.Full); continue }   # open in another program, or no permission
            if (-not $out.ContainsKey($h)) { $out[$h] = New-Object System.Collections.Generic.List[object] }
            $out[$h].Add($f)
        }
        # One list of groups (each group an array). The comma stops PowerShell from unrolling it.
        $res = New-Object System.Collections.Generic.List[object]
        foreach ($v in $out.Values) { if ($v.Count -gt 1) { $res.Add($v.ToArray()) } }
        , $res
    }
    $groups = New-Object System.Collections.Generic.List[object]
    foreach ($size in @($bySize.Keys | Sort-Object -Descending)) {   # biggest first, so a time limit cuts the small ones
        if ($clock.Elapsed.TotalSeconds -gt $TimeLimitSec) { $partial = $true; break }
        $same = $bySize[$size]
        if ($same.Count -lt 2) { continue }
        foreach ($headGroup in (Group-ByHash $same.ToArray() $headBytes)) {
            foreach ($fullGroup in (Group-ByHash $headGroup 0)) {
                $files = @($fullGroup | Sort-Object -Property Modified)
                $groups.Add([pscustomobject]@{ Size = [long]$size; Copies = $files.Count; Wasted = [long]$size * ($files.Count - 1); Files = $files })
            }
        }
    }
    $sha.Dispose()
    $skippedLocked = $locked.Count
    $groups = @($groups | Sort-Object -Property Wasted -Descending)

    # Path in the report: the folder's name and the path inside it. No user name.
    function Get-ShortPath($f) { $f.Root.Label + $f.Full.Substring($f.Root.Path.Length) }

    # ---------- CSV with every group and full paths (stays on this computer) ----------
    $n = 0
    $csvRows = foreach ($g in $groups) {
        $n++
        foreach ($f in $g.Files) {
            [pscustomobject]@{ Group = $n; Size = Format-Size $g.Size; Copies = $g.Copies; Modified = $f.Modified.ToString('yyyy-MM-dd HH:mm'); Path = $f.Full }
        }
    }
    New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    if ($csvRows) { $csvRows | Export-Csv -LiteralPath $csvFile -NoTypeInformation -Encoding UTF8 }
    else { [IO.File]::WriteAllText($csvFile, '"Group","Size","Copies","Modified","Path"' + "`r`n", $utf8Bom) }

    $wasted = [long](($groups | Measure-Object -Property Wasted -Sum).Sum)
    # Time ran out before any duplicate was found: that is "unknown", not "good".
    $status = if ($partial -and $groups.Count -eq 0) { 'info' } elseif ($wasted -gt 5GB) { 'bad' } elseif ($wasted -ge 1GB) { 'warn' } else { 'good' }
    $top = @($groups | Select-Object -First 20 | ForEach-Object {
        [pscustomobject]@{
            SizeText   = Format-Size $_.Size
            Copies     = $_.Copies
            WastedText = Format-Size $_.Wasted
            Files      = @($_.Files | ForEach-Object { [pscustomobject]@{ Path = (Get-ShortPath $_); Modified = $_.Modified.ToString('dd.MM.yyyy') } })
        }
    })

    # ---------- Save and print ----------
    Remove-Item -LiteralPath $recsFile -ErrorAction SilentlyContinue   # never reuse recommendations from an earlier computer
    $data = [pscustomobject]@{
        collectedAt         = (Get-Date).ToString('o')
        device              = $device
        windows             = $windows
        status              = $status
        wastedBytes         = $wasted
        wastedText          = Format-Size $wasted
        groupCount          = $groups.Count
        scannedFiles        = $scanned
        skippedCloud        = $skippedCloud
        skippedLocked       = $skippedLocked
        partial             = $partial
        seconds             = [math]::Round($clock.Elapsed.TotalSeconds, 2)
        folders             = @($roots | ForEach-Object { $_.Label })
        groups              = $top
        csvFile             = $csvFile
        recommendationsFile = $recsFile
    }
    $json = $data | ConvertTo-Json -Depth 6
    [IO.File]::WriteAllText($dataFile, $json, $utf8Bom)
    $json
    exit 0
}

# =========================================================================
# Step 2: report
# =========================================================================
if (-not (Test-Path -LiteralPath $dataFile)) {
    [Console]::Error.WriteLine('NO_DATA: run the check without -Report first.')
    exit 3
}
$data = [IO.File]::ReadAllText($dataFile) | ConvertFrom-Json
$collected = $data.collectedAt
if ($collected -isnot [datetime]) {
    $collected = [datetime]::Parse("$collected", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
}
if (((Get-Date) - $collected).TotalHours -gt 2) {
    [Console]::Error.WriteLine('STALE_DATA: the saved check is more than 2 hours old. Run the check without -Report again.')
    exit 3
}

# One recommendation per line. ReadAllLines detects UTF-8 and UTF-16 by their BOM.
$recs = @()
if (Test-Path -LiteralPath $recsFile) {
    $recs = @([IO.File]::ReadAllLines($recsFile) | ForEach-Object { ($_.Trim() -replace '^([-*•]|\d+[.)])\s*', '').Trim() } | Where-Object { $_ })
    if ($recs | Where-Object { $_ -match '\?{3,}' }) {
        [Console]::Error.WriteLine('RECOMMENDATIONS_ENCODING: the Hebrew in recommendations.txt was lost. Write the file again as UTF-8, with your file-writing tool, not Set-Content.')
        exit 4
    }
}

function ConvertTo-SafeHtml([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
# Free text (recommendations): keeps "OneDrive" and "2.4 GB" in left-to-right order inside Hebrew.
function Format-LtrRuns([string]$s) {
    [regex]::Replace($s, '[A-Za-z0-9][A-Za-z0-9 ,.:/%_+-]*[A-Za-z0-9%]|[A-Za-z0-9]', [Text.RegularExpressions.MatchEvaluator] { param($m) Format-Ltr $m.Value })
}
$now = Get-Date
$groups = @($data.groups | Where-Object { $_ })

# ---------- Summary ----------
$cls = "$($data.status)"
$headline = @{ good = 'מעט מקום מבוזבז'; warn = 'יש מה לפנות'; bad = 'הרבה מקום מבוזבז'; info = 'הבדיקה לא הסתיימה' }[$cls]
$sub = @("נמצאו $($data.groupCount) קבוצות של קבצים כפולים. נבדקו $($data.scannedFiles) קבצים.")
$sub += 'קבצים כפולים הם קבצים עם תוכן זהה בדיוק, גם אם השם שלהם שונה. רק קבצים מ 1 MB ומעלה נבדקו.'
if ($data.partial) { $sub += 'הבדיקה נעצרה בגלל מגבלת הזמן, ולכן היא חלקית: ייתכן שיש עוד כפילויות.' }
if ($data.skippedCloud -eq 1) { $sub += 'קובץ אחד נמצא רק בענן של OneDrive ולא נבדק, כדי לא להוריד אותו למחשב.' }
elseif ($data.skippedCloud -gt 1) { $sub += "$($data.skippedCloud) קבצים נמצאים רק בענן של OneDrive ולא נבדקו, כדי לא להוריד אותם למחשב." }
if ($data.skippedLocked -eq 1) { $sub += 'קובץ אחד לא נבדק, כי הוא פתוח בתוכנה אחרת או שאין הרשאה לקרוא אותו.' }
elseif ($data.skippedLocked -gt 1) { $sub += "$($data.skippedLocked) קבצים לא נבדקו, כי הם פתוחים בתוכנה אחרת או שאין הרשאה לקרוא אותם." }
$summary = "<div class=`"score $cls`"><div class=`"num`" dir=`"ltr`">$(ConvertTo-SafeHtml $data.wastedText)</div><div><div class=`"stitle`">תפוסים בכפילויות: $headline</div><div class=`"ssub`">$(ConvertTo-SafeHtml (Format-LtrRuns ($sub -join ' ')))</div></div></div>"

# ---------- One card per group ----------
$n = 0
$cards = foreach ($g in $groups) {
    $n++
    $files = foreach ($f in @($g.Files)) { "<div class=`"k`" dir=`"ltr`">$(ConvertTo-SafeHtml $f.Path)</div><div class=`"v`">שונה ב $(ConvertTo-SafeHtml $f.Modified)</div>" }
    "<div class=`"row warn`"><div class=`"badge`">$n</div><div class=`"body`"><div class=`"title`">$($g.Copies) עותקים של קובץ בגודל $(Format-Ltr (ConvertTo-SafeHtml $g.SizeText))</div><div class=`"value`">מקום מבוזבז: $(Format-Ltr (ConvertTo-SafeHtml $g.WastedText))</div><div class=`"details`">$($files -join '')</div></div></div>"
}
if ($groups.Count -eq 0 -and $data.partial) {
    $cards = @('<div class="row info"><div class="badge">לא הסתיים</div><div class="body"><div class="title">הבדיקה לא הסתיימה בזמן</div><div class="meaning">בתיקיות יש הרבה מאוד קבצים, והזמן נגמר לפני שנמצאו כפילויות. זה לא אומר שאין כפילויות.</div></div></div>')
} elseif ($groups.Count -eq 0) {
    $cards = @('<div class="row good"><div class="badge">תקין</div><div class="body"><div class="title">לא נמצאו קבצים כפולים</div><div class="meaning">בתיקיות שנבדקו אין שני קבצים עם תוכן זהה.</div></div></div>')
}
$more = ''
if ($data.groupCount -gt $groups.Count) {
    $more = "<div class=`"note`">מוצגות $($groups.Count) הקבוצות הגדולות מתוך $($data.groupCount). הרשימה המלאה נמצאת בקובץ $(Format-Ltr 'duplicates.csv') בתיקייה $(Format-Ltr '.duplicate-check').</div>"
}

$aiBlock = ''
if ($recs.Count -gt 0) {
    $li = foreach ($x in $recs) { "<li>$(ConvertTo-SafeHtml (Format-LtrRuns $x))</li>" }
    $aiBlock = "<div class=`"ai`"><h2>המלצות AI</h2><div class=`"ai-sub`">סוכן ה AI כתב אותן לפי תוצאות הבדיקה של המחשב הזה. לפני שמוחקים קובץ, כדאי לפתוח אותו ולוודא שיש עותק אחר.</div><ol>$($li -join '')</ol></div>"
}
$folders = (@($data.folders) | ForEach-Object { ConvertTo-SafeHtml $_ }) -join ', '

$html = @"
<!DOCTYPE html>
<html lang="he" dir="rtl">
<head>
<meta charset="utf-8">
<title>בדיקת קבצים כפולים</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color: #1b1f24; margin: 0; }
  h1 { font-size: 26px; margin: 0 0 4px; }
  .sub { color: #5b6470; font-size: 13px; margin-bottom: 16px; }
  .device { background: #f3f5f8; border-radius: 10px; padding: 12px 16px; margin-bottom: 14px; font-size: 14px; line-height: 1.7; }
  .device b { display: inline-block; min-width: 110px; }
  .score { display: flex; gap: 16px; align-items: center; border-radius: 10px; padding: 12px 16px; margin-bottom: 18px; page-break-inside: avoid; }
  .score .num { font-size: 30px; font-weight: 800; color: #fff; border-radius: 12px; padding: 14px 18px; white-space: nowrap; flex: none; }
  .score.good { background: #eaf7ef; } .score.good .num { background: #1f9d55; }
  .score.warn { background: #fdf6e3; } .score.warn .num { background: #e0a100; }
  .score.bad  { background: #fdecea; } .score.bad .num  { background: #d93025; }
  .score.info { background: #eef3fb; } .score.info .num { background: #4a7bd0; }
  .stitle { font-size: 18px; font-weight: 700; }
  .ssub { color: #5b6470; font-size: 12px; margin-top: 2px; line-height: 1.5; }
  .row { display: flex; gap: 14px; align-items: flex-start; border: 1px solid #e3e7ec; border-right-width: 6px; border-radius: 10px; padding: 12px 14px; margin-bottom: 10px; page-break-inside: avoid; }
  .row.good { border-right-color: #1f9d55; } .row.warn { border-right-color: #e0a100; } .row.info { border-right-color: #4a7bd0; }
  .badge { font-size: 12px; font-weight: 700; padding: 3px 10px; border-radius: 20px; white-space: nowrap; color: #fff; }
  .good .badge { background: #1f9d55; } .warn .badge { background: #e0a100; } .info .badge { background: #4a7bd0; }
  .body { flex: 1; min-width: 0; }
  .title { font-weight: 700; font-size: 15px; }
  .value { font-size: 16px; margin-top: 2px; }
  .meaning { font-size: 14px; margin-top: 6px; line-height: 1.5; }
  .details { display: grid; grid-template-columns: 1fr max-content; gap: 3px 14px; font-size: 12px; margin-top: 8px; padding: 8px 10px; background: #f7f8fa; border-radius: 8px; }
  .details .k { text-align: left; word-break: break-all; }
  .details .v { color: #5b6470; white-space: nowrap; }
  .note { color: #5b6470; font-size: 13px; margin: 6px 0 10px; }
  .ai { margin-top: 18px; border: 1px solid #c9d8f2; background: #f2f6fd; border-radius: 10px; padding: 12px 16px; page-break-inside: avoid; }
  .ai h2 { font-size: 18px; margin: 0 0 2px; }
  .ai-sub { color: #5b6470; font-size: 12px; margin-bottom: 8px; }
  .ai ol { margin: 0; padding-right: 22px; font-size: 14px; line-height: 1.6; }
  .end { page-break-inside: avoid; }
  .contact { margin-top: 14px; border: 1px solid #9fe9d8; background: #ecfcf8; border-radius: 10px; padding: 12px 16px; font-size: 14px; line-height: 1.6; page-break-inside: avoid; }
  .contact a { color: #1a5fc9; font-weight: 700; }
  .foot { margin-top: 22px; padding-top: 10px; border-top: 1px solid #e3e7ec; font-size: 13px; color: #5b6470; }
  .foot a { color: #1a5fc9; font-weight: 700; }
</style>
</head>
<body>
<h1>בדיקת קבצים כפולים</h1>
<div class="sub">נבדק ב $(ConvertTo-SafeHtml $collected.ToLocalTime().ToString('dd.MM.yyyy HH:mm')). הבדיקה קוראת נתונים בלבד ולא מוחקת שום קובץ.</div>
<div class="device">
  <div><b>דגם</b> $(ConvertTo-SafeHtml $data.device)</div>
  <div><b>Windows</b> $(ConvertTo-SafeHtml $data.windows)</div>
  <div><b>תיקיות שנבדקו</b> $folders</div>
</div>
$summary
$($cards -join "`n")
$more
$aiBlock
<div class="end">
<div class="contact"><b>רוצים שנעבור על הדוח יחד בשיחת טלפון?</b> כתבו לנו ב<a href="https://wa.me/972553181616">וואטסאפ</a> או במייל <a href="mailto:letstalk@soulitek.co.il" dir="ltr">letstalk@soulitek.co.il</a></div>
<div class="foot">הבדיקה נוצרה על ידי SouliTEK. לפרטים: <a href="https://soulitek.co.il">soulitek.co.il</a></div>
</div>
</body>
</html>
"@

$stamp = $now.ToString('yyyy-MM-dd-HHmm')
$work = Join-Path $env:TEMP ("soulitek-duplicates-{0}" -f $PID)
New-Item -ItemType Directory -Path $work -Force | Out-Null
$htmlPath = Join-Path $work 'report.html'
[IO.File]::WriteAllText($htmlPath, $html, $utf8Bom)

# ---------- PDF with Microsoft Edge (headless), HTML fallback ----------
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$pdfPath = Join-Path $OutDir "SouliTEK-duplicate-check-$stamp.pdf"
$edge = $null
foreach ($hive in 'HKLM:', 'HKCU:') {
    $p = (Get-ItemProperty -Path "$hive\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe" -ErrorAction SilentlyContinue).'(default)'
    if ($p -and (Test-Path -LiteralPath $p)) { $edge = $p; break }
}
if ($edge) {
    $edgeArgs = @(
        '--headless=new', '--disable-gpu', '--no-first-run', '--no-pdf-header-footer',
        "--user-data-dir=`"$(Join-Path $work 'edge')`"",
        "--print-to-pdf=`"$pdfPath`"",
        "`"$(([Uri]$htmlPath).AbsoluteUri)`""
    )
    try {
        $proc = Start-Process -FilePath $edge -ArgumentList $edgeArgs -WindowStyle Hidden -PassThru
        [void]$proc.WaitForExit(60000)
        for ($i = 0; $i -lt 20 -and -not (Test-Path -LiteralPath $pdfPath); $i++) { Start-Sleep -Milliseconds 500 }
    } catch { }
}

if (Test-Path -LiteralPath $pdfPath) {
    $reportPath = $pdfPath
} else {
    $reportPath = Join-Path $OutDir "SouliTEK-duplicate-check-$stamp.html"
    Copy-Item -LiteralPath $htmlPath -Destination $reportPath -Force
}
Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue

if (-not $NoOpen) { Start-Process -FilePath $reportPath }

[pscustomobject]@{
    report          = $reportPath
    recommendations = $recs.Count
} | ConvertTo-Json
