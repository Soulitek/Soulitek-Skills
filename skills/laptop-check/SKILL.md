---
name: laptop-check
description: >-
  Checks a Windows laptop, new, used or your own, and opens a Hebrew PDF report
  on screen: battery health, disk health and wear, Windows license and its
  type, last Windows install date, and the serial number with a link to the
  maker's warranty page, with a plain explanation of each finding and AI
  recommendations at the end. Use when the user says "check this laptop",
  "check this laptop before I buy it", "תבדוק את הלפטופ הזה", "תבדוק את הלפטופ
  הזה לפני שאני קונה אותו" or "בדיקת לפטופ", is about to buy a laptop or PC, or
  asks for a battery, disk or license health report of this computer.
license: MIT
compatibility: >-
  Windows 10 or 11 with Windows PowerShell 5.1 and Microsoft Edge. Needs
  terminal access, permission to write two small files to a .laptop-check folder
  in the working folder and one report to the Desktop, and to open it.
metadata:
  author: SouliTEK
  url: https://soulitek.co.il
---

# Laptop check

Checks a Windows laptop and gives the user a PDF report to keep: what was found, what it means, and recommendations written by the agent for this laptop. Works for a laptop someone is about to buy and for the user's own laptop. Made by SouliTEK (soulitek.co.il).

## Why it works this way

- One bundled script does every check. The result is the same on every agent and every run, and the user sees few commands instead of many.
- The script only reads data. A laptop on sale still belongs to the seller, so nothing on it may change.
- The report has no user name, computer name or list of programs, because it is meant to be shown to others. It has the serial number, because the warranty check needs it.
- The script collects the data, the agent writes the recommendations, and the script builds the PDF. So the facts come from Windows, and only the advice comes from the agent.

## Instructions

The script is `scripts/check.ps1` in this skill's folder (the folder that holds this SKILL.md). Always run it with its full path.

### Step 1: Collect the data

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<this skill's folder>/scripts/check.ps1"
```

`-ExecutionPolicy Bypass` applies to this one process only. It lets the script run on computers that block scripts by default, without changing the computer's setting.

Run no other diagnostic commands. The script already covers:

| Check | Source |
|---|---|
| Battery: % of the original capacity left, both capacities, charge cycles, chemistry, maker | `powercfg /batteryreport /xml` |
| Disk: health, model, connection, size, free space, disk errors Windows logged in the last 90 days | `Get-PhysicalDisk`, `Get-Volume`, `Get-WinEvent` (System log, disk events 7, 51, 153) |
| Windows license: status, edition, license type (OEM, Retail, Volume) | `Get-OSLicenseInfo`, CIM `SoftwareLicensingProduct` |
| Last Windows install date, version and build | `Win32_OperatingSystem.InstallDate` |
| Warranty: maker, model, serial number, BIOS, the maker's warranty page | `Win32_BIOS`, `Win32_ComputerSystem` |
| Model, CPU, RAM, Windows version | CIM classes |

Expected output: after about 15 seconds the script prints JSON with `device`, `cpu`, `ramGB`, `windows`, `recommendationsFile` and `checks`. Each check has `Title`, `Value`, `Status` (`good`, `warn`, `bad`, `info`), `Meaning` (what it means, in plain Hebrew), `Details` (label and value pairs), `Note` and `Link`. Nothing opens yet.

### Step 2: Write the recommendations

Write 3 to 5 recommendations to the path in `recommendationsFile` (in `.laptop-check` in the working folder), one per line, in Hebrew, as UTF-8. Use your file-writing tool. In a shell, `Set-Content` in Windows PowerShell 5.1 loses the Hebrew.

Each recommendation:
- Starts with an action for the user: בדקו, בקשו, קחו בחשבון, גבו.
- Rests on a finding in `checks`, and uses only numbers that appear there.
- Is one sentence, with no numbering, markdown or emoji.

Order: first the findings with `bad`, then `warn`, then what the script can't see. The last line always covers that: the screen, keyboard, ports and, on a laptop, the touchpad, charger and body are checked by hand.

Don't give prices, store names or a verdict on the deal ("עסקה טובה", "אל תקנו"). The user decides.

### Step 3: Build the report

Run it after the recommendations file is written, from the same working folder as Step 1.

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<this skill's folder>/scripts/check.ps1" -Report
```

Expected output: the report opens on screen, and the script prints JSON with `report` (the file that opened) and `recommendations` (how many it read).

- `report` ends in `.pdf`: the PDF opened.
- `report` ends in `.html`: Edge could not make the PDF, and the same report opened as a web page.
- `recommendations` is 0: the file was not found. Write it again at `recommendationsFile` and run Step 3 again.
- The command failed: go to Troubleshooting.

### Step 4: Reply to the user

The user may read the reply next to a seller, so keep it short. Answer in the user's language, in exactly these parts, in this order:

1. One line: the report opened on screen, with the `report` path. If it is `.html`, say that it opened as a web page.
2. One short line per item in `checks`, from its `Title` and `Value`. For the warranty item, add its `Link`.
3. The recommendations, as in the report.
4. The last line, as is: `הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il` (in English: `Check created by SouliTEK · soulitek.co.il`).

## How the script rates results

- **Battery:** full charge capacity divided by design capacity. 80% or more is good, 60% to 80% needs attention, below 60% is a problem. These bands follow Microsoft Intune Endpoint analytics. Some battery controllers don't report design capacity; the report then says so.
- **Disk:** the color follows the disk's own health status. Disk errors Windows logged in the last 90 days (event 7, bad block; event 51, read or write error) turn a healthy disk to `warn`. Retried operations (event 153) are only reported. Reading the log needs no administrator rights. Power-on hours, wear and temperature appear only when the agent already runs as administrator, because Windows gives them only to such a session; the report never asks for it.
- **Windows license:** active or not active. A Volume (organization) license is `warn`, because it belongs to an organization, and a KMS activation lapses after 180 days without the organization's server. A Windows in another language may show the status text in that language, so the script confirms with the numeric CIM status.
- **Warranty:** makers offer no open lookup without an API key, so the report shows the serial number and a link to the maker's own lookup page (Dell, Lenovo, HP, ASUS, Acer, Microsoft Surface).

## Examples

### Example 1: a used laptop with a worn battery

User says: "תבדוק את הלפטופ הזה לפני שאני קונה אותו"

Actions: run Step 1, write the recommendations file, run Step 3.

`recommendationsFile`:

```
קחו בחשבון החלפת סוללה בקרוב: נשאר בה 71% מהקיבולת המקורית אחרי 412 מחזורי טעינה.
בקשו מהמוכר את המספר הסידורי PF3ABCDE ובדקו באתר Lenovo אם נשארה אחריות.
בדקו בעצמכם את מה שהבדיקה לא רואה: מסך, מקלדת, משטח מגע, יציאות, מטען ומכסה.
```

Reply:

```
הדוח נפתח על המסך: C:\Users\...\Desktop\SouliTEK-laptop-check-2026-12-06-1350.pdf
- סוללה: נשאר 71% מהקיבולת המקורית
- דיסק: תקין. 477 GB SSD
- רישיון Windows: מופעל
- התקנה אחרונה של Windows: 14.03.2025
- אחריות: מספר סידורי: PF3ABCDE. בדיקת אחריות באתר Lenovo: https://pcsupport.lenovo.com/warranty-lookup
המלצות:
- קחו בחשבון החלפת סוללה בקרוב: נשאר בה 71% מהקיבולת המקורית אחרי 412 מחזורי טעינה.
- בקשו מהמוכר את המספר הסידורי PF3ABCDE ובדקו באתר Lenovo אם נשארה אחריות.
- בדקו בעצמכם את מה שהבדיקה לא רואה: מסך, מקלדת, משטח מגע, יציאות, מטען ומכסה.
הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il
```

### Example 2: a desktop PC

The battery line says no battery was found, and each disk shows the errors Windows logged for it.

## Troubleshooting

### "running scripts is disabled on this system"

**Cause:** the command was run without `-ExecutionPolicy Bypass`.
**Solution:** run the exact command from Step 1 or Step 3.

### `SANDBOX_BLOCKED`, "Access denied" from `Get-CimInstance`, or the report doesn't open

**Cause:** the agent runs commands in a sandbox that blocks Windows system data (WMI/CIM), the Desktop, Edge or opening files. Codex on Windows does this by default. This is not an administrator problem.
**Solution:** run the same command again outside the sandbox: request escalated permissions for it, so the user approves it once. Don't ask the user to run the command by hand. If running outside the sandbox isn't possible, say so in one line and stop.

### `NO_DATA` or `STALE_DATA`

**Cause:** Step 3 ran before Step 1, or more than 2 hours after it.
**Solution:** run Step 1 again, write the recommendations again, then Step 3.

### `RECOMMENDATIONS_ENCODING`

**Cause:** the file was written in a code page that has no Hebrew, so the Hebrew turned into question marks.
**Solution:** write the file again as UTF-8 with your file-writing tool, then run Step 3 again.

### `report` ends in `.html`

**Cause:** Microsoft Edge is missing, or a company policy (`HeadlessModeEnabled`) blocks Edge from running without a window.
**Solution:** nothing to fix. The web page has the same content and can be printed to PDF from the browser.
