<#
  SouliTEK security check.
  Reads data only. It changes nothing on the computer.
  Step 1 (no switch): collects the data, saves it in .security-check in the current folder and prints it as JSON.
  Step 2 (-Report):   builds the Hebrew PDF report, with the AI recommendations the agent wrote, and opens it.
  The CVE check downloads public lists from Microsoft (MSRC) and CISA. It sends only the Windows version name.
  Created by SouliTEK - https://soulitek.co.il
#>
[CmdletBinding()]
param(
    [switch]$Report,
    [string]$OutDir = [Environment]::GetFolderPath('Desktop'),
    [switch]$NoOpen,
    # For testing the CVE check only: check as if Windows were at this build, for example 26300.9711.
    [string]$TestBuild
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# The agent writes the recommendations file here, and agents write freely only inside their working folder.
$stateDir = Join-Path (Get-Location).ProviderPath '.security-check'
try { New-Item -ItemType Directory -Path $stateDir -Force -ErrorAction Stop | Out-Null }
catch { $stateDir = Join-Path $env:TEMP 'soulitek-security-check' }
$dataFile = Join-Path $stateDir 'data.json'
$recsFile = Join-Path $stateDir 'recommendations.txt'
$utf8Bom  = New-Object Text.UTF8Encoding $true

# Keeps "Windows 11" and "CVE-2026-1234" in left-to-right order inside Hebrew text (Unicode LRI ... PDI).
function Format-Ltr([string]$s) { "$([char]0x2066)$s$([char]0x2069)" }

if (-not $Report) {
    # =====================================================================
    # Step 1: collect
    # =====================================================================
    $rows = New-Object System.Collections.Generic.List[object]
    function New-Detail([string]$Label, [string]$Value) { [pscustomobject]@{ Label = $Label; Value = $Value } }
    function Add-Row([string]$Title, [string]$Value, [string]$Status, [object[]]$Details = @(), [string]$Meaning = '', [string]$Note = '', [string]$Link = '', [string]$LinkText = '') {
        # Status: good, warn, bad, info
        $rows.Add([pscustomobject]@{ Title = $Title; Value = $Value; Status = $Status; Details = @($Details); Meaning = $Meaning; Note = $Note; Link = $Link; LinkText = $LinkText })
    }
    function Test-ProductOn([int]$State) { (($State -shr 8) -band 0x10) -eq 0x10 }       # Security Center productState: 0x10 in the middle byte = on
    function Test-ProductOld([int]$State) { ($State -band 0xFF) -eq 0x10 }               # 0x10 in the low byte = definitions out of date

    # ---------- Access check ----------
    # Agent sandboxes (for example Codex on Windows) can block Windows system data (WMI/CIM).
    try { $null = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop }
    catch {
        [Console]::Error.WriteLine('SANDBOX_BLOCKED: access to Windows system data (WMI/CIM) was denied. Run the same command again outside the agent sandbox. Administrator rights are not needed for this.')
        exit 2
    }

    # ---------- Device ----------
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $maker = "$($cs.Manufacturer)".Trim()
    $model = "$($cs.Model)".Trim()
    if ($maker -match 'Lenovo') {
        $friendly = "$((Get-CimInstance -ClassName Win32_ComputerSystemProduct).Version)".Trim()
        if ($friendly) { $model = $friendly }
    }
    $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $relName = if ($cv.DisplayVersion) { "$($cv.DisplayVersion)" } else { "$($cv.ReleaseId)" }
    $windows = ("$($os.Caption) $relName".Trim() -replace '^Microsoft ', '')
    $build = "$($cv.CurrentBuild).$($cv.UBR)"
    if ($TestBuild) { $build = $TestBuild }
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    # Security Center: the antivirus and firewall products Windows knows about. Readable without administrator rights.
    $avProducts = @(); $fwProducts = @()
    try { $avProducts = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop) } catch { }
    try { $fwProducts = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName FirewallProduct -ErrorAction Stop) } catch { }

    # ---------- 1. BitLocker: the Shell property System.Volume.BitLockerProtection (no administrator rights needed) ----------
    $sysDrive = "$env:SystemDrive"
    $bl = $null
    try { $bl = (New-Object -ComObject Shell.Application).NameSpace("$sysDrive\").Self.ExtendedProperty('System.Volume.BitLockerProtection') } catch { }
    $det = @(New-Detail 'כונן' (Format-Ltr $sysDrive))
    $stolen = 'מי שגונב או מוצא את המחשב יכול להוציא ממנו את הדיסק ולקרוא את כל הקבצים, גם בלי הסיסמה של Windows.'
    switch ("$bl") {
        { $_ -in '1', '6' } { Add-Row 'הצפנת דיסק (BitLocker)' 'הדיסק מוצפן' 'good' $det 'הדיסק מוצפן. מי שגונב את המחשב לא יכול לקרוא את הקבצים בלי להיכנס ל Windows.' }
        '3' { Add-Row 'הצפנת דיסק (BitLocker)' 'ההצפנה בתהליך' 'warn' $det 'Windows מצפין את הדיסק עכשיו. עד שזה נגמר, חלק מהקבצים עוד לא מוגנים.' }
        '4' { Add-Row 'הצפנת דיסק (BitLocker)' 'ההצפנה מבוטלת עכשיו' 'warn' $det "Windows מבטל את ההצפנה של הדיסק. בסוף התהליך הדיסק לא יהיה מוצפן. $stolen" }
        '5' { Add-Row 'הצפנת דיסק (BitLocker)' 'ההגנה מושהית' 'warn' $det 'הדיסק מוצפן, אבל ההגנה מושהית, למשל לפני עדכון BIOS. בזמן ההשהיה המפתח שמור גלוי על הדיסק, והקבצים לא מוגנים. בדרך כלל ההגנה חוזרת אחרי הפעלה מחדש.' }
        '8' { Add-Row 'הצפנת דיסק (BitLocker)' 'ההצפנה לא הופעלה עד הסוף' 'bad' $det "הדיסק מוצפן, אבל המפתח שמור גלוי על הדיסק, כי ההצפנה מחכה להפעלה. זה קורה כשהמחשב לא מחובר לחשבון Microsoft או לארגון. בפועל הקבצים לא מוגנים. $stolen" }
        '2' { Add-Row 'הצפנת דיסק (BitLocker)' 'הדיסק לא מוצפן' 'bad' $det $stolen }
        default { Add-Row 'הצפנת דיסק (BitLocker)' 'לא ניתן לבדוק' 'info' $det 'Windows לא מדווח על הצפנה בכונן הזה. ייתכן שגרסת Windows (למשל Home) לא כוללת BitLocker.' }
    }

    # ---------- 2. Antivirus: Get-MpComputerStatus + Security Center ----------
    $mp = $null
    try { $mp = Get-MpComputerStatus -ErrorAction Stop } catch { }
    $others = @($avProducts | Where-Object { "$($_.displayName)" -notmatch 'Defender' -and (Test-ProductOn ([int]$_.productState)) })
    $otherNames = @($others | ForEach-Object { "$($_.displayName)".Trim() } | Sort-Object -Unique)
    $otherOld = @($others | Where-Object { Test-ProductOld ([int]$_.productState) }).Count -gt 0
    $modeHe = @{ 'Normal' = 'פעיל'; 'Passive Mode' = 'פסיבי (לא סורק בזמן אמת)'; 'SxS Passive Mode' = 'פסיבי (לא סורק בזמן אמת)'; 'EDR Block Mode' = 'פסיבי, עם חסימה של EDR'; 'Not running' = 'לא פועל' }
    $det = @()
    if ($otherNames.Count) { $det += New-Detail 'תוכנת אנטי וירוס פעילה' (Format-Ltr ($otherNames -join ', ')) }
    $defOn = $false
    if ($mp) {
        $mode = "$($mp.AMRunningMode)"
        $defOn = ($mp.RealTimeProtectionEnabled -and $mode -eq 'Normal')
        $det += New-Detail (Format-Ltr 'Microsoft Defender') $(if ($modeHe.ContainsKey($mode)) { $modeHe[$mode] } elseif ($defOn) { 'פעיל' } else { Format-Ltr $mode })
        if ($defOn) {
            $det += New-Detail 'עדכון אחרון של הגדרות הווירוסים' ("לפני $([int]$mp.AntivirusSignatureAge) ימים")
            $det += New-Detail (Format-Ltr 'Tamper Protection') $(if ($mp.IsTamperProtected) { 'פועלת' } else { 'כבויה' })
        }
    } else {
        $det += New-Detail (Format-Ltr 'Microsoft Defender') 'לא ניתן לקרוא את המצב'
    }
    if ($defOn) {
        $age = [int]$mp.AntivirusSignatureAge
        $status = if ($age -gt 7) { 'bad' } elseif ($age -gt 3) { 'warn' } else { 'good' }
        $meaning = 'Microsoft Defender פועל וסורק קבצים בזמן אמת.'
        if ($age -gt 3) { $meaning += " הגדרות הווירוסים לא עודכנו $age ימים, ולכן הוא לא מזהה וירוסים חדשים." }
        if (-not $mp.IsTamperProtected) {
            if ($status -eq 'good') { $status = 'warn' }
            $meaning += ' ההגנה מפני שינויים (Tamper Protection) כבויה, ולכן תוכנה זדונית יכולה לכבות את Defender.'
        }
        Add-Row 'אנטי וירוס' 'Microsoft Defender פועל' $status $det $meaning
    } elseif ($otherNames.Count) {
        $status = if ($otherOld) { 'warn' } else { 'good' }
        $meaning = 'תוכנת אנטי וירוס של חברה אחרת מגינה על המחשב, ולכן Microsoft Defender לא סורק בזמן אמת. זה מצב תקין.'
        if ($otherOld) { $meaning += ' Windows מדווח שהגדרות הווירוסים שלה לא מעודכנות.' }
        Add-Row 'אנטי וירוס' "$($otherNames -join ', ') פועל" $status $det $meaning
    } else {
        Add-Row 'אנטי וירוס' 'אין הגנה פעילה מפני וירוסים' 'bad' $det 'שום תוכנת אנטי וירוס לא סורקת קבצים בזמן אמת. קובץ זדוני שמגיע במייל או בהורדה ירוץ בלי שאף אחד יעצור אותו.'
    }

    # ---------- 3. Firewall: Get-NetFirewallProfile + Security Center ----------
    $profHe = @{ 'Domain' = 'רשת של ארגון (Domain)'; 'Private' = 'רשת פרטית (Private)'; 'Public' = 'רשת ציבורית (Public)' }
    $profiles = @()
    try { $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop) }
    catch { try { $profiles = @(Get-NetFirewallProfile -ErrorAction Stop) } catch { } }
    $fwOther = @($fwProducts | Where-Object { Test-ProductOn ([int]$_.productState) } | ForEach-Object { "$($_.displayName)".Trim() } | Sort-Object -Unique)
    $det = @()
    $off = @()
    foreach ($p in $profiles) {
        $on = ("$($p.Enabled)" -eq 'True')
        if (-not $on) { $off += "$($p.Name)" }
        $det += New-Detail $(if ($profHe.ContainsKey("$($p.Name)")) { $profHe["$($p.Name)"] } else { "$($p.Name)" }) $(if ($on) { 'פועלת' } else { 'כבויה' })
    }
    if ($fwOther.Count) { $det += New-Detail 'חומת אש של חברה אחרת' (Format-Ltr ($fwOther -join ', ')) }
    if ($profiles.Count -eq 0 -and $fwOther.Count -eq 0) {
        Add-Row 'חומת אש (Firewall)' 'לא ניתן לבדוק' 'info' $det
    } elseif ($off.Count -eq 0) {
        Add-Row 'חומת אש (Firewall)' 'פועלת בכל סוגי הרשת' 'good' $det 'חומת האש חוסמת חיבורים שמגיעים מבחוץ, גם ברשת ביתית וגם ברשת ציבורית כמו בבית קפה.'
    } elseif ($fwOther.Count) {
        Add-Row 'חומת אש (Firewall)' "$($fwOther -join ', ') פועלת" 'good' $det 'חומת אש של חברה אחרת מגינה על המחשב, ולכן חלק מחומת האש של Windows כבויה. זה מצב תקין.'
    } else {
        $status = if ($off -contains 'Public') { 'bad' } else { 'warn' }
        $names = ($off | ForEach-Object { if ($profHe.ContainsKey($_)) { $profHe[$_] } else { $_ } }) -join ', '
        Add-Row 'חומת אש (Firewall)' 'כבויה בחלק מהרשתות' $status $det "חומת האש כבויה ב: $names. ברשת כזו מחשבים אחרים יכולים להתחבר לשירותים שפתוחים במחשב."
    }

    # ---------- 4 + 5. Windows Update and known CVEs: Windows Update history, MSRC Security Update Guide, CISA KEV ----------
    $impactHe = @{ 'Remote Code Execution' = 'הרצת קוד מרחוק'; 'Elevation of Privilege' = 'השגת הרשאות מנהל'; 'Information Disclosure' = 'חשיפת מידע'; 'Security Feature Bypass' = 'עקיפת מנגנון הגנה'; 'Denial of Service' = 'השבתה'; 'Spoofing' = 'התחזות'; 'Tampering' = 'שינוי נתונים' }
    $en = [Globalization.CultureInfo]::GetCultureInfo('en-US')
    $msrc = 'https://api.msrc.microsoft.com/sug/v2.0/en-US'
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    function Get-Msrc([string]$Path, [string]$Filter, [int]$Top = 0) {
        # The filter must be URL-encoded: the MSRC firewall blocks some raw queries.
        $u = "$msrc/$Path" + '?$filter=' + [uri]::EscapeDataString($Filter)
        if ($Top) { $u += '&$top=' + $Top }
        $out = New-Object System.Collections.Generic.List[object]
        while ($u) {
            $r = Invoke-RestMethod -Uri $u -TimeoutSec 40 -UseBasicParsing
            foreach ($v in @($r.value)) { if ($v) { $out.Add($v) } }
            $u = if ($Top) { $null } else { $r.'@odata.nextLink' }
        }
        $out.ToArray()   # callers wrap the call in @()
    }
    function Get-Component([string]$Title) {
        $t = $Title -replace '\s*Vulnerability$', ''
        foreach ($k in $impactHe.Keys) { $t = $t -replace "\s*$k$", '' }
        $t.Trim()
    }

    $cveState = 'ok'          # ok, offline, unknown-product
    $missing = @{}            # CVE -> affectedProduct row
    $kbInfo = @{}             # KB number -> @{ Build; Url }
    $tooOld = $false; $upTo = ''
    $arch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $archName = switch ($arch) { 'AMD64' { 'x64-based' } 'ARM64' { 'ARM64-based' } default { '32-bit' } }
    $winFamily = if ([int]$cv.CurrentBuild -ge 22000) { 'Windows 11' } else { 'Windows 10' }
    $product = "$winFamily Version $relName for $archName Systems"
    $cur = $null
    try { $cur = [version]"10.0.$build" } catch { }
    $productId = $null
    try {
        foreach ($name in @($product, ($product -replace ' Version ', ' version '))) {
            $hit = @(Get-Msrc 'affectedProduct' "product eq '$name'" 1)
            if ($hit.Count) { $productId = $hit[0].productId; break }
        }
        if (-not $productId -or -not $cur) {
            $cveState = 'unknown-product'
        } else {
            # Windows updates are cumulative. Go back month by month until a month whose fixes are all installed,
            # or until the months before this Windows version existed (they have no data).
            for ($i = 0; $i -le 12; $i++) {
                $rel = (Get-Date).AddMonths(-$i).ToString('yyyy-MMM', $en)
                $monthRows = @(Get-Msrc 'affectedProduct' "productId eq $productId and releaseNumber eq '$rel'")
                $known = 0; $monthMissing = 0
                foreach ($row in $monthRows) {
                    $fixed = @()
                    foreach ($kb in @($row.kbArticles)) {
                        if (-not $kb -or "$($kb.articleName)" -notmatch '^\d+$' -or -not $kb.fixedBuildNumber) { continue }
                        try { $fb = [version]"$($kb.fixedBuildNumber)" } catch { continue }
                        $fixed += $fb
                        $key = "KB$($kb.articleName)"
                        if (-not $kbInfo.ContainsKey($key)) { $kbInfo[$key] = @{ Build = $fb; Url = "$($kb.articleUrl)" } }
                    }
                    if ($fixed.Count -eq 0) { continue }
                    $known++
                    if (-not ($fixed | Where-Object { $_ -le $cur })) {
                        $monthMissing++
                        if (-not $missing.ContainsKey("$($row.cveNumber)")) { $missing["$($row.cveNumber)"] = $row }
                    }
                }
                if ($known -gt 0 -and -not $upTo) { $upTo = $rel }
                if ($known -gt 0 -and $monthMissing -eq 0) { break }
                if ($i -eq 12 -and $monthMissing -gt 0) { $tooOld = $true }   # still missing fixes a year back
            }
        }
    } catch { $cveState = 'offline' }

    # Exploited now: MSRC "Exploitation Detected" and the CISA Known Exploited Vulnerabilities catalog.
    $exploited = @{}          # CVE -> title
    $kevChecked = $false
    if ($cveState -eq 'ok' -and $missing.Count -gt 0) {
        $since = (Get-Date).AddMonths(-14).ToString('yyyy-MM-01T00:00:00Z', $en)
        try { foreach ($v in @(Get-Msrc 'vulnerability' "exploited eq 'Yes' and releaseDate gt $since")) { if ($missing.ContainsKey("$($v.cveNumber)")) { $exploited["$($v.cveNumber)"] = "$($v.cveTitle)" } } } catch { }
        try {
            $kev = Invoke-RestMethod -Uri 'https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json' -TimeoutSec 40 -UseBasicParsing
            $kevChecked = $true
            foreach ($v in @($kev.vulnerabilities)) {
                if ($missing.ContainsKey("$($v.cveID)") -and -not $exploited.ContainsKey("$($v.cveID)")) { $exploited["$($v.cveID)"] = "$($v.vulnerabilityName)" }
            }
        } catch { }
    }

    # Windows Update history. Defender definition updates (daily) and Store apps are left out.
    $hist = @()
    try {
        $searcher = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
        $count = $searcher.GetTotalHistoryCount()
        if ($count -gt 0) {
            $hist = @($searcher.QueryHistory(0, [math]::Min($count, 400)) |
                Where-Object { $_.Operation -eq 1 -and $_.ResultCode -in 2, 3 -and "$($_.Title)" -match 'KB\d{6,7}' -and "$($_.Title)" -notmatch 'KB(2267602|4052623|915597)\b' } |
                Sort-Object -Property Date -Descending)
        }
    } catch { }
    $rebootPending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
                     (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    # The last Windows security update: the newest installed KB that MSRC lists for this Windows. Otherwise the newest update.
    $lastOs = $hist | Where-Object { "$($_.Title)" -match 'KB(\d{6,7})' -and $kbInfo.ContainsKey("KB$($Matches[1])") } | Select-Object -First 1
    $lastLabel = 'עדכון האבטחה האחרון של Windows'
    if (-not $lastOs) { $lastOs = $hist | Select-Object -First 1; $lastLabel = 'העדכון האחרון שהותקן' }

    $det = @((New-Detail 'גרסת Windows' (Format-Ltr $windows)), (New-Detail 'Build' (Format-Ltr $build)))
    foreach ($h in @($hist | Select-Object -First 5)) {
        $t = "$($h.Title)"; if ($t.Length -gt 95) { $t = $t.Substring(0, 92) + '...' }
        $det += New-Detail ($h.Date.ToLocalTime().ToString('dd.MM.yyyy')) (Format-Ltr $t)
    }
    if ($rebootPending) { $det += New-Detail 'הפעלה מחדש' 'עדכון מחכה להפעלה מחדש' }
    if ($lastOs) {
        $days = [int]((Get-Date) - $lastOs.Date.ToLocalTime()).TotalDays
        $status = if ($days -gt 60) { 'bad' } elseif ($days -gt 35) { 'warn' } else { 'good' }
        $meaning = if ($status -eq 'good') { 'Windows מקבל עדכוני אבטחה כרגיל. Microsoft משחררת עדכון אבטחה פעם בחודש.' }
                   else { "$lastLabel הותקן לפני $days ימים. Microsoft משחררת עדכון אבטחה פעם בחודש, כך שהמחשב פספס עדכונים." }
        if ($rebootPending) {
            if ($status -eq 'good') { $status = 'warn' }
            $meaning += ' עדכון כבר הותקן, אבל הוא ייכנס לתוקף רק אחרי הפעלה מחדש של המחשב.'
        }
        Add-Row 'עדכוני Windows' "$lastLabel הותקן לפני $days ימים" $status $det $meaning
    } else {
        $status = if ($rebootPending) { 'warn' } else { 'info' }
        Add-Row 'עדכוני Windows' 'לא ניתן לקרוא את היסטוריית העדכונים' $status $det
    }

    # The CVE row.
    $cveTitle = 'פרצות אבטחה ידועות (CVE)'
    $scope = 'הבדיקה מכסה את Windows עצמו, לא תוכנות אחרות כמו Office או הדפדפן.'
    if ($cveState -eq 'offline') {
        Add-Row $cveTitle 'לא ניתן היה לבדוק' 'info' @() 'הבדיקה צריכה חיבור לאינטרנט כדי להוריד את רשימת הפרצות מ Microsoft.'
    } elseif ($cveState -eq 'unknown-product') {
        Add-Row $cveTitle 'הגרסה לא נמצאה ברשימה של Microsoft' 'warn' @(New-Detail 'גרסה שחיפשנו' (Format-Ltr $product)) "Microsoft לא מפרסמת עדכוני אבטחה לגרסה הזו של Windows. בדרך כלל זה אומר שהגרסה כבר לא נתמכת, ולכן פרצות חדשות בה לא מתוקנות."
    } elseif ($missing.Count -eq 0) {
        $upToText = if ($upTo) { [datetime]::ParseExact($upTo, 'yyyy-MMM', $en).ToString('MM.yyyy') } else { '' }
        Add-Row $cveTitle 'אין פרצות ידועות שלא תוקנו' 'good' @(New-Detail 'נבדק מול' (Format-Ltr $product)) "כל עדכוני האבטחה ש Microsoft פרסמה לגרסה הזו מותקנים, עד העדכון של $upToText. $scope"
    } else {
        $all = @($missing.Values)
        $crit = @($all | Where-Object { "$($_.severity)" -eq 'Critical' })
        $imp  = @($all | Where-Object { "$($_.severity)" -eq 'Important' })
        $nExp = $exploited.Count
        $status = if ($nExp -gt 0 -or $crit.Count -gt 0) { 'bad' } else { 'warn' }
        $det = @(
            (New-Detail 'מנוצלות עכשיו בתקיפות' "$nExp"),
            (New-Detail 'קריטיות (Critical)' "$($crit.Count)"),
            (New-Detail 'חשובות (Important)' "$($imp.Count)"),
            (New-Detail 'אחרות' "$($all.Count - $crit.Count - $imp.Count)")
        )
        foreach ($id in @($exploited.Keys | Sort-Object)) {
            $row = $missing[$id]
            $imp1 = if ($impactHe.ContainsKey("$($row.impact)")) { $impactHe["$($row.impact)"] } else { "$($row.impact)" }
            $det += New-Detail (Format-Ltr $id) ("$(Format-Ltr (Get-Component $exploited[$id])) · $imp1 · מנוצלת עכשיו בתקיפות")
        }
        $topCrit = @($crit | Where-Object { -not $exploited.ContainsKey("$($_.cveNumber)") } |
            Sort-Object -Property @{ Expression = { [double]"$($_.baseScore)" } } -Descending | Select-Object -First 5)
        foreach ($row in $topCrit) {
            $title = ''
            try { $title = "$((@(Get-Msrc 'vulnerability' "cveNumber eq '$($row.cveNumber)'" 1))[0].cveTitle)" } catch { }
            $imp1 = if ($impactHe.ContainsKey("$($row.impact)")) { $impactHe["$($row.impact)"] } else { "$($row.impact)" }
            $comp = if ($title) { (Format-Ltr (Get-Component $title)) + ' · ' } else { '' }
            $det += New-Detail (Format-Ltr "$($row.cveNumber)") ("$comp$imp1 · קריטית, ציון $(Format-Ltr "$($row.baseScore)")")
        }
        # The fix: the cumulative update with the newest build among the missing fixes.
        $fixKb = $null; $fixBuild = $null
        foreach ($row in $all) {
            foreach ($kb in @($row.kbArticles)) {
                if (-not $kb -or "$($kb.articleName)" -notmatch '^\d+$') { continue }
                $k = "KB$($kb.articleName)"
                if ($kbInfo.ContainsKey($k) -and (-not $fixBuild -or $kbInfo[$k].Build -gt $fixBuild)) { $fixKb = $k; $fixBuild = $kbInfo[$k].Build }
            }
        }
        $meaning = "Microsoft כבר פרסמה תיקון ל $($all.Count) פרצות אבטחה ב Windows, והתיקון לא מותקן במחשב הזה."
        if ($nExp -eq 1) { $meaning += ' אחת מהן מנוצלת כבר בתקיפות אמיתיות, ולכן היא הסכנה הכי גדולה.' }
        elseif ($nExp -gt 1) { $meaning += " $nExp מהן מנוצלות כבר בתקיפות אמיתיות, ולכן הן הסכנה הכי גדולה." }
        if ($tooOld) { $meaning += ' המחשב לא עודכן יותר משנה, ולכן יש כנראה עוד פרצות ישנות יותר שלא נספרו כאן.' }
        if (-not $kevChecked) { $meaning += ' רשימת הפרצות המנוצלות של CISA לא הורדה, ולכן ייתכן שיש עוד פרצות מנוצלות.' }
        $meaning += " $scope"
        $note = if ($fixKb) { 'התיקון: התקינו את העדכון המצטבר האחרון של Windows:' } else { 'התיקון: התקינו את כל עדכוני Windows דרך Windows Update.' }
        $url = if ($fixKb -and $kbInfo[$fixKb].Url) { $kbInfo[$fixKb].Url } else { '' }
        Add-Row $cveTitle "$($all.Count) פרצות ידועות לא תוקנו" $status $det $meaning $note $url $(if ($fixKb) { "$fixKb ($(Format-Ltr "$fixBuild"))" } else { '' })
    }

    # ---------- 6. Secure Boot (registry) + TPM (Plug and Play device, no administrator rights needed) ----------
    $sb = $null
    try { $sb = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop).UEFISecureBootEnabled } catch { }
    $tpm = ''
    try {
        $dev = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPDeviceID LIKE 'ACPI\\MSFT0101%' OR PNPDeviceID LIKE 'ACPI\\PNP0C31%'" -ErrorAction Stop)
        if ($dev | Where-Object { "$($_.PNPDeviceID)" -like 'ACPI\MSFT0101*' -and $_.ConfigManagerErrorCode -eq 0 }) { $tpm = '2.0' }
        elseif ($dev | Where-Object { $_.ConfigManagerErrorCode -eq 0 }) { $tpm = '1.2' }
    } catch { }
    $sbText = switch ("$sb") { '1' { 'פועל' } '0' { 'כבוי' } default { 'לא נתמך (BIOS ישן, לא UEFI)' } }
    $det = @((New-Detail (Format-Ltr 'Secure Boot') $sbText), (New-Detail (Format-Ltr 'TPM') $(if ($tpm) { Format-Ltr "TPM $tpm" } else { 'לא נמצא' })))
    $sbOk = ("$sb" -eq '1'); $tpmOk = ($tpm -eq '2.0')
    if ($sbOk -and $tpmOk) {
        Add-Row 'Secure Boot ו TPM' 'שניהם פועלים' 'good' $det 'Secure Boot מונע מתוכנה זדונית לרוץ לפני ש Windows עולה. שבב ה TPM שומר את מפתח ההצפנה של BitLocker.'
    } else {
        $miss = @()
        if (-not $sbOk) { $miss += 'Secure Boot כבוי או לא נתמך, ולכן תוכנה זדונית יכולה להיטען לפני Windows ולהסתתר מהאנטי וירוס.' }
        if (-not $tpmOk) { $miss += $(if ($tpm) { 'שבב ה TPM ישן (גרסה 1.2), ו Windows 11 צריך גרסה 2.0.' } else { 'לא נמצא שבב TPM, ולכן BitLocker לא יכול לשמור את המפתח בשבב.' }) }
        $status = if (-not $sbOk -and -not $tpm) { 'bad' } else { 'warn' }
        Add-Row 'Secure Boot ו TPM' $(if (-not $sbOk -and -not $tpmOk) { 'שניהם חסרים' } elseif (-not $sbOk) { 'Secure Boot כבוי' } else { 'אין TPM 2.0' }) $status $det ($miss -join ' ')
    }

    # ---------- 7. Local administrators: count only, no names ----------
    $adminCount = $null; $userIsAdmin = $null
    try {
        $sid = New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'
        $groupName = $sid.Translate([Security.Principal.NTAccount]).Value.Split('\')[-1]
        $group = [ADSI]"WinNT://./$groupName,group"
        $adminCount = @($group.psbase.Invoke('Members')).Count
    } catch { }
    try {
        # whoami lists the Administrators SID also when UAC filters it (deny-only), so this works in a normal session.
        $userIsAdmin = [bool](& whoami.exe /groups /fo csv 2>$null | Select-String -SimpleMatch 'S-1-5-32-544')
    } catch { }
    $det = @()
    if ($null -ne $adminCount) { $det += New-Detail 'חשבונות וקבוצות עם הרשאות מנהל' "$adminCount" }
    if ($null -ne $userIsAdmin) { $det += New-Detail 'המשתמש שעובד עכשיו הוא מנהל' $(if ($userIsAdmin) { 'כן' } else { 'לא' }) }
    if ($null -eq $adminCount) {
        Add-Row 'משתמשים עם הרשאות מנהל' 'לא ניתן לבדוק' 'info' $det
    } else {
        $status = 'good'; $meaning = @()
        if ($userIsAdmin) { $status = 'warn'; $meaning += 'המשתמש שעובד במחשב כל יום הוא מנהל. אם הוא פותח קובץ זדוני, הקובץ יכול לקבל שליטה מלאה במחשב. עדיף לעבוד עם משתמש רגיל, ולהשתמש בחשבון מנהל רק כשצריך.' }
        elseif ($null -ne $userIsAdmin) { $meaning += 'המשתמש שעובד במחשב כל יום הוא משתמש רגיל. כך קובץ זדוני לא מקבל שליטה מלאה במחשב.' }
        if ($adminCount -gt 3) { $status = 'warn'; $meaning += "יש $adminCount חשבונות וקבוצות עם הרשאות מנהל. כל אחד מהם הוא עוד דרך להשתלט על המחשב." }
        Add-Row 'משתמשים עם הרשאות מנהל' "$adminCount חשבונות וקבוצות" $status $det ($meaning -join ' ')
    }

    # ---------- 8. Backup: OneDrive folder backup + File History ----------
    $odRoots = @($env:OneDrive, $env:OneDriveCommercial, $env:OneDriveConsumer | Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') + '\' } | Sort-Object -Unique)
    $odRunning = [bool](Get-Process -Name OneDrive -ErrorAction SilentlyContinue)
    $folders = [ordered]@{ 'שולחן העבודה' = 'Desktop'; 'מסמכים' = 'MyDocuments'; 'תמונות' = 'MyPictures' }
    $det = @()
    $backed = 0
    foreach ($k in $folders.Keys) {
        $path = [Environment]::GetFolderPath($folders[$k]).TrimEnd('\') + '\'
        $inOd = [bool]($odRoots | Where-Object { $path.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) })
        if ($inOd) { $backed++ }
        $det += New-Detail $k $(if ($inOd) { 'מגובה ב OneDrive' } else { 'לא מגובה ב OneDrive' })
    }
    $det += New-Detail (Format-Ltr 'OneDrive') $(if (-not $odRoots.Count) { 'לא מחובר' } elseif ($odRunning) { 'פועל' } else { 'לא פועל עכשיו' })
    $fh = Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\FileHistory\Configuration\Config1.xml')
    $det += New-Detail (Format-Ltr 'File History') $(if ($fh) { 'מוגדר' } else { 'לא מוגדר' })
    $other = 'אם יש גיבוי אחר, למשל לשרת או לשירות ענן אחר, הבדיקה לא רואה אותו.'
    if ($backed -eq 3 -and $odRunning) {
        Add-Row 'גיבוי' 'התיקיות החשובות מגובות ב OneDrive' 'good' $det 'שולחן העבודה, המסמכים והתמונות נשמרים גם בענן. אם המחשב נגנב, מתקלקל או נפגע מכופרה, הקבצים לא הולכים לאיבוד.'
    } elseif ($backed -gt 0) {
        $meaning = 'רק חלק מהתיקיות החשובות מגובות ב OneDrive. קבצים בתיקיות האחרות ילכו לאיבוד אם המחשב נגנב או מתקלקל.'
        if (-not $odRunning) { $meaning = 'התיקיות נמצאות ב OneDrive, אבל OneDrive לא פועל עכשיו, ולכן שינויים חדשים לא מגיעים לענן.' }
        Add-Row 'גיבוי' $(if ($backed -lt 3) { "$backed מתוך 3 תיקיות מגובות" } else { 'OneDrive לא פועל' }) 'warn' $det "$meaning $other"
    } elseif ($fh) {
        Add-Row 'גיבוי' 'File History מוגדר' 'good' $det "File History שומר עותקים של הקבצים בכונן נוסף. כדאי לבדוק מדי פעם שהכונן מחובר ושהגיבוי האחרון עדכני. $other"
    } else {
        Add-Row 'גיבוי' 'לא נמצא גיבוי' 'warn' $det "לא נמצא גיבוי של OneDrive או של File History. אם המחשב נגנב, מתקלקל או נפגע מכופרה, הקבצים עלולים ללכת לאיבוד. $other"
    }

    # ---------- Score: good = 100, warn = 50, bad = 0. Rows that could not be checked don't count. ----------
    $rated = @($rows | Where-Object { $_.Status -in 'good', 'warn', 'bad' })
    $score = if ($rated.Count) { [int][math]::Round((($rated | ForEach-Object { @{ good = 100; warn = 50; bad = 0 }[$_.Status] }) | Measure-Object -Sum).Sum / $rated.Count) } else { $null }

    # ---------- Save and print ----------
    New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    Remove-Item -LiteralPath $recsFile -ErrorAction SilentlyContinue   # never reuse recommendations from an earlier computer
    $data = [pscustomobject]@{
        collectedAt         = (Get-Date).ToString('o')
        device              = "$maker $model".Trim()
        windows             = $windows
        build               = $build
        isAdmin             = $isAdmin
        score               = $score
        cveCheck            = $cveState
        checks              = $rows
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
# Free text (recommendations, explanations): keeps "CVE-2026-1234" and "Windows 11" in left-to-right order inside Hebrew.
function Format-LtrRuns([string]$s) {
    [regex]::Replace($s, '[A-Za-z0-9][A-Za-z0-9 ,.:/%_+-]*[A-Za-z0-9%]|[A-Za-z0-9]', [Text.RegularExpressions.MatchEvaluator] { param($m) Format-Ltr $m.Value })
}
$statusHe = @{ good = 'תקין'; warn = 'שימו לב'; bad = 'בעיה'; info = 'מידע' }
$now = Get-Date

$cards = foreach ($r in @($data.checks)) {
    $details = @($r.Details | Where-Object { $_ })
    $grid = ''
    if ($details.Count -gt 0) {
        $items = foreach ($dt in $details) { "<div class=`"k`">$(ConvertTo-SafeHtml $dt.Label)</div><div class=`"v`">$(ConvertTo-SafeHtml $dt.Value)</div>" }
        $grid = "<div class=`"details`">$($items -join '')</div>"
    }
    $meaning = if ($r.Meaning) { "<div class=`"meaning`">$(ConvertTo-SafeHtml (Format-LtrRuns $r.Meaning))</div>" } else { '' }
    $link = if ($r.Link) { "<a href=`"$(ConvertTo-SafeHtml $r.Link)`">$(ConvertTo-SafeHtml $r.LinkText)</a>" } else { '' }
    $note = if ($r.Note -or $link) { "<div class=`"note`">$(ConvertTo-SafeHtml $r.Note) $link</div>" } else { '' }
    "<div class=`"row $($r.Status)`"><div class=`"badge`">$(ConvertTo-SafeHtml $statusHe[$r.Status])</div><div class=`"body`"><div class=`"title`">$(ConvertTo-SafeHtml $r.Title)</div><div class=`"value`">$(ConvertTo-SafeHtml $r.Value)</div>$meaning$grid$note</div></div>"
}

$scoreBlock = ''
if ($null -ne $data.score) {
    $s = [int]$data.score
    $cls = if ($s -ge 80) { 'good' } elseif ($s -ge 50) { 'warn' } else { 'bad' }
    $txt = @{ good = 'מצב טוב'; warn = 'יש מה לשפר'; bad = 'דורש טיפול' }[$cls]
    $scoreBlock = "<div class=`"score $cls`"><div class=`"num`">$s</div><div><div class=`"stitle`">ציון אבטחה: $txt</div><div class=`"ssub`">מתוך 100. כל בדיקה תקינה שווה 100, בדיקה עם &quot;שימו לב&quot; שווה 50, ובעיה שווה 0. הציון הוא הממוצע.</div></div></div>"
}

$aiBlock = ''
if ($recs.Count -gt 0) {
    $li = foreach ($x in $recs) { "<li>$(ConvertTo-SafeHtml (Format-LtrRuns $x))</li>" }
    $aiBlock = "<div class=`"ai`"><h2>המלצות AI</h2><div class=`"ai-sub`">סוכן ה AI כתב אותן לפי תוצאות הבדיקה של המחשב הזה. הן לא מחליפות בדיקה של טכנאי.</div><ol>$($li -join '')</ol></div>"
}

$html = @"
<!DOCTYPE html>
<html lang="he" dir="rtl">
<head>
<meta charset="utf-8">
<title>בדיקת אבטחה</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color: #1b1f24; margin: 0; }
  h1 { font-size: 26px; margin: 0 0 4px; }
  .sub { color: #5b6470; font-size: 13px; margin-bottom: 16px; }
  .device { background: #f3f5f8; border-radius: 10px; padding: 12px 16px; margin-bottom: 14px; font-size: 14px; line-height: 1.7; }
  .device b { display: inline-block; min-width: 70px; }
  .score { display: flex; gap: 16px; align-items: center; border-radius: 10px; padding: 12px 16px; margin-bottom: 18px; page-break-inside: avoid; }
  .score .num { font-size: 40px; font-weight: 800; color: #fff; border-radius: 50%; width: 78px; height: 78px; display: flex; align-items: center; justify-content: center; flex: none; }
  .score.good { background: #eaf7ef; } .score.good .num { background: #1f9d55; }
  .score.warn { background: #fdf6e3; } .score.warn .num { background: #e0a100; }
  .score.bad  { background: #fdecea; } .score.bad .num  { background: #d93025; }
  .stitle { font-size: 18px; font-weight: 700; }
  .ssub { color: #5b6470; font-size: 12px; margin-top: 2px; }
  .row { display: flex; gap: 14px; align-items: flex-start; border: 1px solid #e3e7ec; border-right-width: 6px; border-radius: 10px; padding: 12px 14px; margin-bottom: 10px; page-break-inside: avoid; }
  .row.good { border-right-color: #1f9d55; } .row.warn { border-right-color: #e0a100; }
  .row.bad  { border-right-color: #d93025; } .row.info { border-right-color: #4a7bd0; }
  .badge { font-size: 12px; font-weight: 700; padding: 3px 10px; border-radius: 20px; white-space: nowrap; color: #fff; }
  .good .badge { background: #1f9d55; } .warn .badge { background: #e0a100; }
  .bad .badge  { background: #d93025; } .info .badge { background: #4a7bd0; }
  .body { flex: 1; }
  .title { font-weight: 700; font-size: 15px; }
  .value { font-size: 18px; margin-top: 2px; }
  .meaning { font-size: 14px; margin-top: 6px; line-height: 1.5; }
  .details { display: grid; grid-template-columns: max-content 1fr; gap: 3px 14px; font-size: 13px; margin-top: 8px; padding: 8px 10px; background: #f7f8fa; border-radius: 8px; }
  .details .k { color: #5b6470; }
  .note { color: #5b6470; font-size: 13px; margin-top: 6px; }
  .note a { color: #1a5fc9; }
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
<h1>בדיקת אבטחה</h1>
<div class="sub">נבדק ב $(ConvertTo-SafeHtml $collected.ToLocalTime().ToString('dd.MM.yyyy HH:mm')). הבדיקה קוראת נתונים בלבד ולא משנה דבר במחשב.</div>
<div class="device">
  <div><b>דגם</b> $(ConvertTo-SafeHtml $data.device)</div>
  <div><b>Windows</b> $(ConvertTo-SafeHtml $data.windows)</div>
  <div><b>Build</b> <span dir="ltr">$(ConvertTo-SafeHtml $data.build)</span></div>
</div>
$scoreBlock
$($cards -join "`n")
$aiBlock
<div class="end">
<div class="contact"><b>רוצים שנעבור על הדוח יחד בשיחת טלפון?</b> כתבו לנו ב<a href="https://wa.me/972553181616">וואטסאפ</a> או במייל <a href="mailto:letstalk@soulitek.co.il" dir="ltr">letstalk@soulitek.co.il</a></div>
<div class="foot">הבדיקה נוצרה על ידי SouliTEK. לפרטים: <a href="https://soulitek.co.il">soulitek.co.il</a></div>
</div>
</body>
</html>
"@

$stamp = $now.ToString('yyyy-MM-dd-HHmm')
$work = Join-Path $env:TEMP ("soulitek-security-{0}" -f $PID)
New-Item -ItemType Directory -Path $work -Force | Out-Null
$htmlPath = Join-Path $work 'report.html'
[IO.File]::WriteAllText($htmlPath, $html, $utf8Bom)

# ---------- PDF with Microsoft Edge (headless), HTML fallback ----------
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$pdfPath = Join-Path $OutDir "SouliTEK-security-check-$stamp.pdf"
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
    $reportPath = Join-Path $OutDir "SouliTEK-security-check-$stamp.html"
    Copy-Item -LiteralPath $htmlPath -Destination $reportPath -Force
}
Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue

if (-not $NoOpen) { Start-Process -FilePath $reportPath }

[pscustomobject]@{
    report          = $reportPath
    recommendations = $recs.Count
} | ConvertTo-Json
