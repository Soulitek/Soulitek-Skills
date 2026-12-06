<#
  SouliTEK laptop check.
  Reads data only. It changes nothing on the computer.
  Step 1 (no switch): collects the data, saves it in .laptop-check in the current folder and prints it as JSON.
  Step 2 (-Report):   builds the Hebrew PDF report, with the AI recommendations the agent wrote, and opens it.
  Created by SouliTEK - https://soulitek.co.il
#>
[CmdletBinding()]
param(
    [switch]$Report,
    [string]$OutDir = [Environment]::GetFolderPath('Desktop'),
    [switch]$NoOpen
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

# The agent writes the recommendations file here, and agents write freely only inside their working folder.
$stateDir = Join-Path (Get-Location).ProviderPath '.laptop-check'
try { New-Item -ItemType Directory -Path $stateDir -Force -ErrorAction Stop | Out-Null }
catch { $stateDir = Join-Path $env:TEMP 'soulitek-laptop-check' }
$dataFile = Join-Path $stateDir 'data.json'
$recsFile = Join-Path $stateDir 'recommendations.txt'
$utf8Bom  = New-Object Text.UTF8Encoding $true

# Keeps "224 GB SSD" in left-to-right order inside Hebrew text (Unicode LRI ... PDI).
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

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    # ---------- Access check ----------
    # Agent sandboxes (for example Codex on Windows) can block Windows system data (WMI/CIM).
    # Stop with one clear message, so the agent knows to run the command outside the sandbox.
    try { $null = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop }
    catch {
        [Console]::Error.WriteLine('SANDBOX_BLOCKED: access to Windows system data (WMI/CIM) was denied. Run the same command again outside the agent sandbox. Administrator rights are not needed for this.')
        exit 2
    }

    # ---------- Device ----------
    $cs   = Get-CimInstance -ClassName Win32_ComputerSystem
    $os   = Get-CimInstance -ClassName Win32_OperatingSystem
    $bios = Get-CimInstance -ClassName Win32_BIOS
    $cpu  = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
    $ramGB = [math]::Round(((Get-CimInstance -ClassName Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum).Sum) / 1GB)

    $maker = "$($cs.Manufacturer)".Trim()
    $model = "$($cs.Model)".Trim()
    if ($maker -match 'Lenovo') {
        # On Lenovo, Win32_ComputerSystem.Model is the machine type. The product name is in Win32_ComputerSystemProduct.Version.
        $friendly = "$((Get-CimInstance -ClassName Win32_ComputerSystemProduct).Version)".Trim()
        if ($friendly) { $model = $friendly }
    }
    $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $windows = "$($os.Caption) $($cv.DisplayVersion)".Trim()
    $build = if ($cv.CurrentBuild) { "$($cv.CurrentBuild).$($cv.UBR)" } else { "$($os.BuildNumber)" }

    # ---------- Battery: powercfg /batteryreport /xml ----------
    $chemHe = @{ 'LION' = 'ליתיום יון'; 'LI-I' = 'ליתיום יון'; 'LIP' = 'ליתיום פולימר'; 'LIPO' = 'ליתיום פולימר' }
    $batXml = Join-Path $env:TEMP ("soulitek-battery-{0}.xml" -f $PID)
    try {
        & powercfg.exe /batteryreport /output $batXml /xml | Out-Null
        $bx = [xml](Get-Content -LiteralPath $batXml -Raw -Encoding UTF8)
        $bats = @($bx.BatteryReport.Batteries.Battery | Where-Object { $_ })
        if ($bats.Count -eq 0) {
            Add-Row 'סוללה' 'לא נמצאה סוללה במחשב' 'info' @() 'זה תקין במחשב נייח. בלפטופ זה אומר שהסוללה מנותקת או לא מזוהה.'
        }
        $n = 0
        foreach ($b in $bats) {
            $n++
            $title = if ($bats.Count -gt 1) { "סוללה $n" } else { 'סוללה' }
            $design = 0.0; $full = 0.0
            [void][double]::TryParse("$($b.DesignCapacity)", [ref]$design)
            [void][double]::TryParse("$($b.FullChargeCapacity)", [ref]$full)
            $cycles = "$($b.CycleCount)".Trim()
            $det = @()
            if ($design -gt 0) { $det += New-Detail 'קיבולת מקורית' (Format-Ltr ('{0:N0} mWh' -f $design)) }
            if ($full -gt 0)   { $det += New-Detail 'קיבולת מלאה היום' (Format-Ltr ('{0:N0} mWh' -f $full)) }
            if ($cycles -match '^\d+$' -and [int]$cycles -gt 0) { $det += New-Detail 'מחזורי טעינה' $cycles }
            $chem = "$($b.Chemistry)".Trim()
            if ($chem) { $det += New-Detail 'סוג' $(if ($chemHe.ContainsKey($chem)) { $chemHe[$chem] } else { Format-Ltr $chem }) }
            $mf = "$($b.Manufacturer)".Trim()
            if ($mf) { $det += New-Detail 'יצרן הסוללה' (Format-Ltr $mf) }
            if ($design -gt 0 -and $full -gt 0) {
                $pct = [math]::Round($full / $design * 100)
                # Intune Endpoint analytics: below 60% most impacted, 60% to 80% moderately impacted.
                if ($pct -ge 80) {
                    $status = 'good'; $meaning = "הסוללה מחזיקה $pct% מהזמן שהחזיקה כשהייתה חדשה. זה מצב טוב."
                } elseif ($pct -ge 60) {
                    $status = 'warn'; $meaning = "הסוללה מחזיקה בערך $pct% מהזמן שהחזיקה כשהייתה חדשה. ביום עבודה מחוץ לבית זה מורגש."
                } else {
                    $status = 'bad'; $meaning = "הסוללה שחוקה ומחזיקה רק בערך $pct% מהזמן המקורי. בדרך כלל צריך להחליף סוללה כזו."
                }
                Add-Row $title "נשאר $pct% מהקיבולת המקורית" $status $det $meaning
            } else {
                Add-Row $title 'הסוללה לא מדווחת קיבולת מקורית' 'info' $det 'בלי קיבולת מקורית אי אפשר לחשב כמה הסוללה נשחקה.'
            }
        }
    } catch {
        Add-Row 'סוללה' 'לא ניתן לקרוא את נתוני הסוללה' 'info'
    } finally {
        Remove-Item -LiteralPath $batXml -ErrorAction SilentlyContinue
    }

    # ---------- Disks: Get-PhysicalDisk + Get-StorageReliabilityCounter ----------
    $healthHe = @{ 'Healthy' = 'תקין'; '0' = 'תקין'; 'Warning' = 'אזהרה'; '1' = 'אזהרה'; 'Unhealthy' = 'לא תקין'; '2' = 'לא תקין' }
    $busNames = @{ '17' = 'NVMe'; '11' = 'SATA'; '10' = 'SAS'; '8' = 'RAID' }
    $sysLetter = "$env:SystemDrive".TrimEnd(':')
    $sysDisk = $null; $sysVol = $null
    try {
        $sysDisk = "$((Get-Partition -DriveLetter $sysLetter -ErrorAction Stop).DiskNumber)"
        $sysVol  = Get-Volume -DriveLetter $sysLetter -ErrorAction Stop
    } catch { }
    # Disk errors Windows wrote to the System log in the last 90 days. Readable without administrator rights.
    # disk 7 = bad block, 51 = error during a paging (read/write) operation, 153 = IO operation retried.
    $diskEvents = @{}
    $evs = @()
    try {
        $evs = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'disk'; Id = 7, 51, 153; StartTime = (Get-Date).AddDays(-90) } -ErrorAction Stop)
    } catch { $evs = @() }   # "No events were found" also lands here
    foreach ($e in $evs) {
        if ("$($e.Message)" -match '(?:Harddisk|Disk |דיסק )(\d+)') {
            $k = "$($Matches[1])"
            if (-not $diskEvents.ContainsKey($k)) { $diskEvents[$k] = @{ 7 = 0; 51 = 0; 153 = 0 } }
            $diskEvents[$k][[int]$e.Id]++
        }
    }

    $disks = @(Get-PhysicalDisk | Where-Object { "$($_.BusType)" -notin @('USB', 'SD', 'MMC', '7', '12', '13') })
    $n = 0
    foreach ($d in $disks) {
        $n++
        $title = if ($disks.Count -gt 1) { "דיסק $n" } else { 'דיסק' }
        $health = "$($d.HealthStatus)"
        $status = switch ($health) { { $_ -in 'Healthy', '0' } { 'good' } { $_ -in 'Warning', '1' } { 'warn' } { $_ -in 'Unhealthy', '2' } { 'bad' } default { 'info' } }
        $lead = switch ($status) {
            'bad'  { 'הדיסק עצמו מדווח על תקלה. המידע עליו בסכנה, וצריך להחליף אותו.' }
            'warn' { 'הדיסק עצמו מדווח על בעיה. כדאי להחליף אותו בקרוב.' }
            'good' { 'הדיסק מדווח שהוא תקין.' }
            default { 'הדיסק לא מדווח על המצב שלו.' }
        }
        $healthText = if ($healthHe.ContainsKey($health)) { $healthHe[$health] } else { 'לא ידוע' }
        $sizeGB = [math]::Round($d.Size / 1GB)
        $media = "$($d.MediaType)"
        $kind = switch ($media) { { $_ -in 'SSD', '4' } { 'SSD' } { $_ -in 'HDD', '3' } { 'HDD' } default { '' } }
        $bus = "$($d.BusType)"
        if ($busNames.ContainsKey($bus)) { $bus = $busNames[$bus] }

        $det = @()
        if ("$($d.FriendlyName)".Trim()) { $det += New-Detail 'דגם' (Format-Ltr "$($d.FriendlyName)".Trim()) }
        $det += New-Detail 'סוג ונפח' (Format-Ltr "$sizeGB GB $kind".Trim())
        if ($bus -and $bus -ne 'Unknown') { $det += New-Detail 'חיבור' (Format-Ltr $bus) }
        if ($sysVol -and "$($d.DeviceId)" -eq $sysDisk) {
            $det += New-Detail ("מקום פנוי בכונן " + (Format-Ltr "$($sysLetter):")) ("$(Format-Ltr ('{0:N0} GB' -f ($sysVol.SizeRemaining / 1GB))) פנויים מתוך $(Format-Ltr ('{0:N0} GB' -f ($sysVol.Size / 1GB)))")
        }

        $extra = @()
        $ev = $diskEvents["$($d.DeviceId)"]
        if (-not $ev) { $ev = @{ 7 = 0; 51 = 0; 153 = 0 } }
        $det += New-Detail 'שגיאות ב 90 הימים האחרונים' ("בלוקים פגומים: $($ev[7]) · שגיאות קריאה וכתיבה: $($ev[51]) · ניסיונות חוזרים: $($ev[153])")
        if ($ev[7] -gt 0 -or $ev[51] -gt 0) {
            if ($status -eq 'good') { $status = 'warn' }
            if ($ev[7] -gt 0)  { $extra += "ב 90 הימים האחרונים Windows רשם $($ev[7]) פעמים בלוק פגום בדיסק. זה סימן לדיסק שמתחיל להתקלקל." }
            if ($ev[51] -gt 0) { $extra += "ב 90 הימים האחרונים Windows רשם $($ev[51]) שגיאות בקריאה או בכתיבה לדיסק." }
        } elseif ($ev[153] -gt 0) {
            $extra += "ב 90 הימים האחרונים Windows נאלץ לנסות שוב $($ev[153]) פעולות בדיסק, בלי שגיאות קשות."
        } else {
            $extra += 'ביומן של Windows אין שגיאות של הדיסק הזה ב 90 הימים האחרונים.'
        }
        $rc = $null
        try { $rc = $d | Get-StorageReliabilityCounter -ErrorAction Stop } catch { $rc = $null }
        if ($rc) {
            if ($rc.PowerOnHours -gt 0) {
                $det += New-Detail 'שעות עבודה' ('{0:N0}' -f [int64]$rc.PowerOnHours)
                $extra += ("הוא עבד {0:N0} שעות, בערך {1:N1} שנים של 8 שעות ביום." -f [int64]$rc.PowerOnHours, ($rc.PowerOnHours / (8 * 365)))
            }
            if ($null -ne $rc.Wear) {
                $det += New-Detail 'שחיקה' "$($rc.Wear)%"
                $extra += "הוא נשחק $($rc.Wear)% מתוך 100% שהיצרן הגדיר כסוף החיים שלו."
            }
            if ($rc.Temperature -gt 0) { $det += New-Detail 'טמפרטורה' (Format-Ltr "$($rc.Temperature)°C") }
            $errs = [int64]$rc.ReadErrorsUncorrected + [int64]$rc.WriteErrorsUncorrected
            if ($null -ne $rc.ReadErrorsUncorrected -or $null -ne $rc.WriteErrorsUncorrected) {
                $det += New-Detail 'שגיאות שלא תוקנו' ('{0:N0}' -f $errs)
                if ($errs -gt 0) {
                    $extra += 'יש שגיאות קריאה או כתיבה שהדיסק לא הצליח לתקן.'
                    if ($status -eq 'good') { $status = 'warn' }
                }
            }
        }
        Add-Row $title ("$healthText. " + (Format-Ltr "$sizeGB GB $kind".Trim())) $status $det ((@($lead) + $extra) -join ' ')
    }

    # ---------- Windows license: Get-OSLicenseInfo, CIM SoftwareLicensingProduct ----------
    $licensed = $false
    $licKnown = $false
    if (Get-Command -Name Get-OSLicenseInfo -ErrorAction SilentlyContinue) {
        try {
            $lic = Get-OSLicenseInfo | Where-Object { $_.PartialProductKey } | Select-Object -First 1
            if ($lic) { $licKnown = $true; $licensed = ("$($lic.LicenseStatus)" -eq 'Licensed') }
        } catch { }
    }
    $sl = $null
    try {
        $sl = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" |
              Select-Object -First 1
    } catch { }
    if ($sl -and -not $licensed) {
        # LicenseStatus 1 = Licensed. Also covers a LicenseStatus text in another language.
        $licKnown = $true; $licensed = ($sl.LicenseStatus -eq 1)
    }
    $channel = ''
    if ($sl) {
        $channel = "$($sl.ProductKeyChannel)".Trim()
        if (-not $channel -and "$($sl.Description)" -match '(OEM|RETAIL|VOLUME)\w*') { $channel = $Matches[0] }
    }
    $det = @(New-Detail 'מהדורה' (Format-Ltr "$($os.Caption)".Trim()))
    $licStatus = 'good'; $chanMeaning = ''
    switch -Regex ($channel) {
        '^OEM:DM' {
            $det += New-Detail 'סוג רישיון' "רישיון דיגיטלי מהיצרן $(Format-Ltr '(OEM)')"
            $chanMeaning = 'הרישיון הגיע עם המחשב ושמור בו, ו Windows מופעל שוב לבד אחרי התקנה מחדש.'
        }
        '^OEM' {
            $det += New-Detail 'סוג רישיון' "רישיון מהיצרן $(Format-Ltr '(OEM)')"
            $chanMeaning = 'הרישיון הגיע עם המחשב מהיצרן.'
        }
        '^RETAIL' {
            $det += New-Detail 'סוג רישיון' "רישיון שנקנה בנפרד $(Format-Ltr '(Retail)')"
            $chanMeaning = 'הרישיון נקנה בנפרד מהמחשב, ואפשר להעביר אותו בין מחשבים.'
        }
        'GVLK|KMS' {
            $det += New-Detail 'סוג רישיון' "רישיון ארגוני $(Format-Ltr '(Volume, KMS)')"
            $chanMeaning = 'זה רישיון של ארגון. מחשב שהופעל דרך שרת של הארגון צריך להתחבר אליו שוב, אחרת ההפעלה פגה אחרי 180 יום.'
            $licStatus = 'warn'
        }
        '^VOLUME' {
            $det += New-Detail 'סוג רישיון' "רישיון ארגוני $(Format-Ltr '(Volume)')"
            $chanMeaning = 'זה רישיון של ארגון, לא רישיון שהגיע עם המחשב.'
            $licStatus = 'warn'
        }
    }
    if (-not $licKnown) {
        Add-Row 'רישיון Windows' 'לא ניתן לבדוק' 'info' $det 'Windows לא החזיר את מצב הרישיון.'
    } elseif ($licensed) {
        Add-Row 'רישיון Windows' 'מופעל' $licStatus $det ("Windows מופעל כחוק. $chanMeaning".Trim())
    } else {
        Add-Row 'רישיון Windows' 'לא מופעל' 'bad' $det ('Windows לא מופעל. בלי הפעלה מופיע סימן מים, ואי אפשר לשנות חלק מהגדרות המראה. ' + $chanMeaning).Trim()
    }

    # ---------- Last Windows install date: Win32_OperatingSystem.InstallDate ----------
    if ($os.InstallDate) {
        $days = [int]((Get-Date) - $os.InstallDate).TotalDays
        $det = @(
            (New-Detail 'גרסת Windows' (Format-Ltr $windows)),
            (New-Detail 'Build' (Format-Ltr $build))
        )
        Add-Row 'התקנה אחרונה של Windows' ($os.InstallDate.ToString('dd.MM.yyyy')) 'info' $det '' "לפני $days ימים"
    }

    # ---------- Warranty: serial number + the maker's warranty page ----------
    $serial = "$($bios.SerialNumber)".Trim()
    if ($serial -match '^(To be filled.*|Default string|System Serial Number|None|0+)$') { $serial = '' }
    $warranty = @(
        @{ Match = 'Dell';               Name = 'Dell';      Url = 'https://www.dell.com/support/home/' },
        @{ Match = 'Lenovo';             Name = 'Lenovo';    Url = 'https://pcsupport.lenovo.com/warranty-lookup' },
        @{ Match = '^HP|Hewlett';        Name = 'HP';        Url = 'https://support.hp.com/check-warranty' },
        @{ Match = 'ASUS';               Name = 'ASUS';      Url = 'https://www.asus.com/support/warranty-status-inquiry/' },
        @{ Match = 'Acer';               Name = 'Acer';      Url = 'https://www.acer.com/us-en/support' },
        @{ Match = 'Microsoft';          Name = 'Microsoft'; Url = 'https://mybusinessservice.surface.com/en-US/CheckWarranty/CheckWarranty' }
    ) | Where-Object { $maker -match $_.Match } | Select-Object -First 1
    $det = @()
    if ($maker) { $det += New-Detail 'יצרן' (Format-Ltr $maker) }
    if ($model) { $det += New-Detail 'דגם' (Format-Ltr $model) }
    if ($serial) { $det += New-Detail 'מספר סידורי' (Format-Ltr $serial) }
    $biosVer = "$($bios.SMBIOSBIOSVersion)".Trim()
    if ($biosVer) {
        $biosDate = if ($bios.ReleaseDate) { ', מתאריך ' + $bios.ReleaseDate.ToString('dd.MM.yyyy') } else { '' }
        $det += New-Detail 'גרסת BIOS' ((Format-Ltr $biosVer) + $biosDate)
    }
    $serialText = if ($serial) { "מספר סידורי: $serial" } else { 'לא נמצא מספר סידורי' }
    $meaning = 'אין ליצרנים בדיקת אחריות פתוחה. מכניסים את המספר הסידורי באתר של היצרן ורואים עד מתי יש אחריות.'
    if (-not $serial) {
        Add-Row 'אחריות' $serialText 'info' $det
    } elseif ($warranty) {
        Add-Row 'אחריות' $serialText 'info' $det $meaning 'העתיקו את המספר הסידורי לאתר היצרן:' $warranty.Url "בדיקת אחריות באתר $($warranty.Name)"
    } else {
        Add-Row 'אחריות' $serialText 'info' $det $meaning 'בדקו את האחריות באתר היצרן עם המספר הסידורי'
    }

    # ---------- Save and print ----------
    New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    Remove-Item -LiteralPath $recsFile -ErrorAction SilentlyContinue   # never reuse recommendations from an earlier laptop
    $data = [pscustomobject]@{
        collectedAt         = (Get-Date).ToString('o')
        device              = "$maker $model".Trim()
        cpu                 = "$($cpu.Name)".Trim()
        ramGB               = $ramGB
        windows             = $windows
        isAdmin             = $isAdmin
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
# Free text (recommendations, explanations): keeps "68 GB" and "Windows 11" in left-to-right order inside Hebrew.
function Format-LtrRuns([string]$s) {
    [regex]::Replace($s, '[A-Za-z0-9][A-Za-z0-9 ,.:/%_()+-]*[A-Za-z0-9%)]|[A-Za-z0-9]', [Text.RegularExpressions.MatchEvaluator] { param($m) Format-Ltr $m.Value })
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
<title>בדיקת לפטופ</title>
<style>
  @page { size: A4; margin: 14mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color: #1b1f24; margin: 0; }
  h1 { font-size: 26px; margin: 0 0 4px; }
  .sub { color: #5b6470; font-size: 13px; margin-bottom: 16px; }
  .device { background: #f3f5f8; border-radius: 10px; padding: 12px 16px; margin-bottom: 18px; font-size: 14px; line-height: 1.7; }
  .device b { display: inline-block; min-width: 70px; }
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
<h1>בדיקת לפטופ</h1>
<div class="sub">נבדק ב $(ConvertTo-SafeHtml $collected.ToLocalTime().ToString('dd.MM.yyyy HH:mm')). הבדיקה קוראת נתונים בלבד ולא משנה דבר במחשב.</div>
<div class="device">
  <div><b>דגם</b> $(ConvertTo-SafeHtml $data.device)</div>
  <div><b>מעבד</b> $(ConvertTo-SafeHtml $data.cpu)</div>
  <div><b>זיכרון</b> <span dir="ltr">$($data.ramGB) GB</span></div>
  <div><b>Windows</b> $(ConvertTo-SafeHtml $data.windows)</div>
</div>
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
$work = Join-Path $env:TEMP ("soulitek-check-{0}" -f $PID)
New-Item -ItemType Directory -Path $work -Force | Out-Null
$htmlPath = Join-Path $work 'report.html'
[IO.File]::WriteAllText($htmlPath, $html, $utf8Bom)

# ---------- PDF with Microsoft Edge (headless), HTML fallback ----------
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$pdfPath = Join-Path $OutDir "SouliTEK-laptop-check-$stamp.pdf"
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
    $reportPath = Join-Path $OutDir "SouliTEK-laptop-check-$stamp.html"
    Copy-Item -LiteralPath $htmlPath -Destination $reportPath -Force
}
Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue

if (-not $NoOpen) { Start-Process -FilePath $reportPath }

[pscustomobject]@{
    report          = $reportPath
    recommendations = $recs.Count
} | ConvertTo-Json
