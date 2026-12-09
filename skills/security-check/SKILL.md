---
name: security-check
description: >-
  Checks the security of a Windows computer and opens a Hebrew PDF report on
  screen with a security score from 0 to 100: BitLocker disk encryption, the
  antivirus (Microsoft Defender or another product), the firewall, Windows
  updates, known Windows CVEs that are not fixed on this computer (and which of
  them attackers exploit now), Secure Boot and TPM, how many accounts have
  administrator rights, and backup (OneDrive, File History). Each finding has a
  plain explanation, and AI recommendations come at the end. Use when the user
  says "check the security of this computer", "security check", "is this
  computer protected", "תבדוק את האבטחה של המחשב", "בדיקת אבטחה" or "המחשב
  מעודכן?", or asks which CVEs affect this computer.
license: MIT
compatibility: >-
  Windows 10 or 11 with Windows PowerShell 5.1 and Microsoft Edge. Needs
  terminal access, internet access for the CVE check, permission to write two
  small files to a .security-check folder in the working folder and one report
  to the Desktop, and to open it.
metadata:
  author: SouliTEK
  url: https://soulitek.co.il
---

# Security check

Checks the security of a Windows computer and gives the user a PDF report to keep: a security score, what was found, what it means, and recommendations written by the agent for this computer. Made by SouliTEK (soulitek.co.il).

## Why it works this way

- One bundled script does every check. The result is the same on every agent and every run, and the user sees few commands instead of many.
- The script only reads data. It changes no setting, even one that is wrong. The user decides what to fix.
- The report has no user name, computer name, account names or file paths, because it is meant to be shown to others.
- The CVE check downloads public lists from Microsoft and CISA. It sends only the name of the Windows version, for example `Windows 11 Version 24H2 for x64-based Systems`.
- The script collects the data, the agent writes the recommendations, and the script builds the PDF. So the facts come from Windows and Microsoft, and only the advice comes from the agent.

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
| BitLocker on the system drive | Shell property `System.Volume.BitLockerProtection` |
| Antivirus: Microsoft Defender mode, real-time protection, definitions age, Tamper Protection, or another antivirus | `Get-MpComputerStatus`, CIM `root/SecurityCenter2` |
| Firewall: Domain, Private and Public profiles, or another firewall | `Get-NetFirewallProfile`, CIM `root/SecurityCenter2` |
| Windows updates: the last 5 installed, days since the last security update, restart pending | Windows Update history (`Microsoft.Update.Session`), registry |
| Known CVEs that are not fixed: count by severity, the ones exploited now, the 5 worst Critical ones, the update that fixes them | MSRC Security Update Guide API, CISA Known Exploited Vulnerabilities |
| Secure Boot and TPM | Registry, CIM `Win32_PnPEntity` |
| Administrators: how many accounts and groups, and whether the current user is one | ADSI, `whoami /groups` |
| Backup: Desktop, Documents and Pictures in OneDrive, File History | Known folder paths, OneDrive process |

Expected output: after 10 to 30 seconds the script prints JSON with `device`, `windows`, `build`, `score`, `cveCheck`, `recommendationsFile` and `checks`. Each check has `Title`, `Value`, `Status` (`good`, `warn`, `bad`, `info`), `Meaning` (what it means, in plain Hebrew), `Details` (label and value pairs), `Note` and `Link`. Nothing opens yet. `isAdmin` only says whether the script itself ran elevated. Whether the user is an administrator is in the administrators check.

### Step 2: Write the recommendations

Write 3 to 5 recommendations to the path in `recommendationsFile` (in `.security-check` in the working folder), one per line, in Hebrew, as UTF-8. Use your file-writing tool. In a shell, `Set-Content` in Windows PowerShell 5.1 loses the Hebrew.

Each recommendation:
- Starts with an action for the user: התקינו, הפעילו, גבו, בדקו, בקשו.
- Rests on a finding in `checks`, and uses only numbers, CVE IDs and KB numbers that appear there.
- Is one sentence, with no numbering, markdown or emoji.

Order: first the findings with `bad`, then `warn`, then what the script can't see. If CVEs are exploited now, the first line says to install the update in `Link` and names those CVE IDs. The last line always covers what the script can't see: strong passwords, MFA on email and cloud accounts, and backup that is not OneDrive.

Don't name or recommend antivirus or backup products, and give no prices. The user decides.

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

Answer in the user's language, in exactly these parts, in this order:

1. One line: the report opened on screen, with the `report` path. If it is `.html`, say that it opened as a web page.
2. One line with the `score` out of 100.
3. One short line per item in `checks`, from its `Title` and `Value`. For the CVE item, add the CVE IDs that are exploited now and the `Link`.
4. The recommendations, as in the report.
5. The last line, as is: `הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il` (in English: `Check created by SouliTEK · soulitek.co.il`).

## How the script rates results

- **Score:** each check with `good` is worth 100, `warn` 50 and `bad` 0. The score is the average. Checks with `info` (could not be checked) don't count.
- **BitLocker:** encrypted is `good`. Encrypting, decrypting or suspended is `warn`. Not encrypted, or "waiting for activation" (encrypted, but the key is stored in the clear) is `bad`.
- **Antivirus:** Defender active with definitions up to 3 days old and Tamper Protection on is `good`. Definitions 4 to 7 days old or Tamper Protection off is `warn`, older is `bad`. When another antivirus is on, Defender is passive, and that is `good`. No active antivirus is `bad`.
- **Firewall:** all three profiles on, or another firewall on, is `good`. The Public profile off is `bad`, another profile off is `warn`.
- **Windows updates:** the last security update up to 35 days ago is `good`, 36 to 60 days is `warn`, more is `bad`. A pending restart turns `good` to `warn`.
- **CVEs:** Windows updates are cumulative, so the build number shows which fixes are installed. The script reads every CVE that Microsoft fixed for this Windows version, month by month back from today, and counts the ones whose fix is in a newer build than this computer's. None is `good`. Any CVE that is exploited now (MSRC "Exploited: Yes" or the CISA KEV list) or Critical is `bad`. Others only is `warn`. It covers Windows itself, not Office or browsers. A Windows version that Microsoft no longer lists is `warn`, because it usually gets no more security fixes.
- **Secure Boot and TPM:** both on, with TPM 2.0, is `good`. One of them missing is `warn`, both missing is `bad`.
- **Administrators:** the current user is a member of Administrators, or more than 3 accounts and groups are, is `warn`.
- **Backup:** Desktop, Documents and Pictures in OneDrive with OneDrive running, or File History set up, is `good`. Anything less is `warn`, because the script can't see other backup tools.

## Examples

### Example 1: a computer that missed two months of updates

User says: "תבדוק את האבטחה של המחשב"

Actions: run Step 1, write the recommendations file, run Step 3.

`recommendationsFile`:

```
התקינו עכשיו את העדכון KB5132061: הוא סוגר 599 פרצות ידועות, ו CVE-2026-111497 מהן מנוצלת כבר בתקיפות.
גבו את שולחן העבודה והמסמכים: לא נמצא גיבוי של OneDrive או של File History.
בקשו לעבוד ביום יום עם משתמש רגיל, כי המשתמש הנוכחי הוא מנהל.
בדקו בעצמכם את מה שהבדיקה לא רואה: סיסמאות חזקות, אימות דו שלבי (MFA) במייל ובענן, וגיבוי שאינו OneDrive.
```

Reply:

```
הדוח נפתח על המסך: C:\Users\...\Desktop\SouliTEK-security-check-2026-12-07-1638.pdf
ציון אבטחה: 75 מתוך 100
- הצפנת דיסק (BitLocker): הדיסק מוצפן
- אנטי וירוס: ESET Security פועל
- חומת אש (Firewall): פועלת בכל סוגי הרשת
- עדכוני Windows: עדכון האבטחה האחרון של Windows הותקן לפני 64 ימים
- פרצות אבטחה ידועות (CVE): 599 פרצות ידועות לא תוקנו. מנוצלת עכשיו: CVE-2026-111497. העדכון שמתקן: https://support.microsoft.com/help/5132061
- Secure Boot ו TPM: שניהם פועלים
- משתמשים עם הרשאות מנהל: 2 חשבונות וקבוצות
- גיבוי: לא נמצא גיבוי
המלצות:
- התקינו עכשיו את העדכון KB5132061: הוא סוגר 599 פרצות ידועות, ו CVE-2026-111497 מהן מנוצלת כבר בתקיפות.
- גבו את שולחן העבודה והמסמכים: לא נמצא גיבוי של OneDrive או של File History.
- בקשו לעבוד ביום יום עם משתמש רגיל, כי המשתמש הנוכחי הוא מנהל.
- בדקו בעצמכם את מה שהבדיקה לא רואה: סיסמאות חזקות, אימות דו שלבי (MFA) במייל ובענן, וגיבוי שאינו OneDrive.
הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il
```

### Example 2: no internet

`cveCheck` is `offline`, and the CVE item says it could not be checked. The other checks work. Add one recommendation: run the check again when the computer is online.

## Troubleshooting

### "running scripts is disabled on this system"

**Cause:** the command was run without `-ExecutionPolicy Bypass`.
**Solution:** run the exact command from Step 1 or Step 3.

### `SANDBOX_BLOCKED`, "Access denied" from `Get-CimInstance`, or the report doesn't open

**Cause:** the agent runs commands in a sandbox that blocks Windows system data (WMI/CIM), the Desktop, Edge or opening files. Codex on Windows does this by default. This is not an administrator problem.
**Solution:** run the same command again outside the sandbox: request escalated permissions for it, so the user approves it once. Don't ask the user to run the command by hand. If running outside the sandbox isn't possible, say so in one line and stop.

### `cveCheck` is `offline` on a computer that has internet

**Cause:** the agent sandbox blocks network access, or a proxy or firewall blocks `api.msrc.microsoft.com`.
**Solution:** run Step 1 again outside the sandbox, as above. If it is still `offline`, the network blocks it; say so in the reply.

### `NO_DATA` or `STALE_DATA`

**Cause:** Step 3 ran before Step 1, or more than 2 hours after it.
**Solution:** run Step 1 again, write the recommendations again, then Step 3.

### `RECOMMENDATIONS_ENCODING`

**Cause:** the file was written in a code page that has no Hebrew, so the Hebrew turned into question marks.
**Solution:** write the file again as UTF-8 with your file-writing tool, then run Step 3 again.

### `report` ends in `.html`

**Cause:** Microsoft Edge is missing, or a company policy (`HeadlessModeEnabled`) blocks Edge from running without a window.
**Solution:** nothing to fix. The web page has the same content and can be printed to PDF from the browser.
