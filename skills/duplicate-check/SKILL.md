---
name: duplicate-check
description: >-
  Finds duplicate files (files with exactly the same content, even with
  different names) in the user folders of a Windows computer: Desktop,
  Documents, Downloads, Pictures, Videos and Music. Shows how much space they
  waste and opens a Hebrew PDF report on screen with the biggest groups and AI
  recommendations on which copy to keep. Reads only, deletes nothing. Use when
  the user says "find duplicate files", "duplicate check", "do I have duplicate
  files", "תמצא קבצים כפולים", "בדיקת כפילויות" or "יש לי קבצים כפולים?".
license: MIT
compatibility: >-
  Windows 10 or 11 with Windows PowerShell 5.1 and Microsoft Edge. Needs
  terminal access, read access to the user folders, permission to write three
  small files to a .duplicate-check folder in the working folder and one report
  to the Desktop, and to open it.
metadata:
  author: SouliTEK
  url: https://soulitek.co.il
---

# Duplicate check

Finds duplicate files in the user folders and gives the user a PDF report to keep: how much space the duplicates waste, the biggest groups, and recommendations written by the agent for this computer. Made by SouliTEK (soulitek.co.il).

## Why it works this way

- One bundled script does the whole scan. The result is the same on every agent and every run, and the user sees few commands instead of many.
- The script only reads files. It never deletes, moves or renames a file. The user decides what to delete.
- Duplicates are found by content, not by name: first by size, then by a SHA256 hash of the first 64KB, then by a SHA256 hash of the whole file. Two files with different names and the same content are duplicates.
- Only files of 1MB and up are checked. Smaller files waste little space and slow the scan.
- Program folders are skipped: `node_modules`, `.git`, `.venv`, `venv`, `__pycache__`, and `PowerShell\Modules`. The copies in them are needed by the program, and deleting one breaks it.
- OneDrive files that are only in the cloud are not read, because reading them would download them. Junctions and symbolic links to folders are not followed.
- The scan stops after 100 seconds, so it never hangs on a big disk. Then the report says the check is partial. If time runs out before any duplicate is found, the result is "did not finish", never "no duplicates".
- The report has file paths, because a duplicate report without them is useless. Each path starts at the user folder (`מסמכים\Invoices\a.pdf`), so the user name and computer name don't appear. The full list with full paths stays in a local CSV file.

## Instructions

The script is `scripts/check.ps1` in this skill's folder (the folder that holds this SKILL.md). Always run it with its full path.

### Step 1: Scan

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<this skill's folder>/scripts/check.ps1"
```

`-ExecutionPolicy Bypass` applies to this one process only. It lets the script run on computers that block scripts by default, without changing the computer's setting.

Run no other commands to look for duplicates, and don't open or read the user's files yourself.

Give this command a timeout of at least 5 minutes (in Claude Code, `timeout: 300000`). The default 2-minute timeout can stop it before it prints anything.

Expected output: after a few seconds to about 2 minutes, the script prints JSON with:

| Field | Meaning |
|---|---|
| `status` | `good` (under 1GB wasted), `warn` (1GB to 5GB), `bad` (over 5GB), `info` (time ran out before any duplicate was found: unknown, not good) |
| `wastedText`, `wastedBytes` | Space that would be freed by keeping one copy of each group |
| `groupCount` | How many groups of duplicates were found |
| `groups` | The 20 groups that waste the most space. Each has `SizeText`, `Copies`, `WastedText` and `Files` (`Path` from the user folder, `Modified` date) |
| `scannedFiles`, `skippedCloud`, `skippedLocked`, `partial`, `seconds` | How many files were seen, skipped because they are only in OneDrive, skipped because another program locks them or they can't be read, whether the 100 seconds ran out, and how long the scan took |
| `csvFile` | Every group with full paths, in `.duplicate-check/duplicates.csv` |
| `recommendationsFile` | Where to write the recommendations |

Nothing opens yet.

### Step 2: Write the recommendations

Write 3 to 5 recommendations to the path in `recommendationsFile` (in `.duplicate-check` in the working folder), one per line, in Hebrew, as UTF-8. Use your file-writing tool. In a shell, `Set-Content` in Windows PowerShell 5.1 loses the Hebrew.

Each recommendation:
- Starts with an action for the user: מחקו, השאירו, בדקו, העבירו, רוקנו.
- Rests on the groups in the JSON, and uses only sizes, folder names and file names that appear there.
- Is one sentence, with no numbering, markdown or emoji.

What to recommend:
- Which copy to keep in the biggest groups. Prefer the copy in an organized folder (Documents, Pictures) over the copy in Downloads or on the Desktop, and the older copy if the folders are alike.
- A pattern, if one shows: many copies in Downloads (a file downloaded twice), names like `(1)` or `- Copy`, the same photos in two folders.
- The last line always says to empty the Recycle Bin after deleting, because deleted files keep using space until then.

If `groupCount` is 0 and `status` is `good`, write 1 to 2 lines only: no duplicates were found, and to run the check again after a big copy or backup.

If `status` is `info`, never say there are no duplicates. Write 1 to 2 lines: the check did not finish in time, so it doesn't show whether there are duplicates, and to run it again when the computer is idle (a second run is usually faster).

Don't recommend duplicate-finder or cleaner products, and don't offer to delete files yourself. The user decides.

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
2. One line: `wastedText` taken by duplicates, in `groupCount` groups. If `partial` is true, add that the check is partial. If `status` is `info`, say instead that the check did not finish in time.
3. Up to 10 groups from `groups`, one line each: copies, size, and the paths.
4. One line: the full list is in the `csvFile` path.
5. The recommendations, as in the report.
6. The last line, as is: `הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il` (in English: `Check created by SouliTEK · soulitek.co.il`).

If the user then asks you to delete files, explain that this skill only checks, and that they can delete the files they choose in File Explorer.

## Examples

### Example 1: files downloaded twice

User says: "תמצא לי קבצים כפולים"

Actions: run Step 1, write the recommendations file, run Step 3.

`recommendationsFile`:

```
השאירו את setup.iso בתיקייה מסמכים ומחקו את שני העותקים שלו בהורדות, וכך יתפנו 480 MB.
מחקו את הסרטון בשולחן העבודה, כי אותו סרטון בגודל 1.8 GB נמצא גם בתיקייה וידאו.
בדקו את הקבצים עם (1) בשם בהורדות: הם הורדו פעמיים.
רוקנו את סל המחזור אחרי המחיקה, כי עד אז הקבצים עדיין תופסים מקום.
```

Reply:

```
הדוח נפתח על המסך: C:\Users\...\Desktop\SouliTEK-duplicate-check-2026-12-09-1400.pdf
3.2 GB תפוסים בכפילויות, ב 41 קבוצות.
- 2 עותקים, 1.8 GB: שולחן העבודה\wedding.mp4, וידאו\wedding.mp4
- 3 עותקים, 240 MB: הורדות\setup.iso, הורדות\setup (1).iso, מסמכים\setup.iso
...
הרשימה המלאה: C:\...\.duplicate-check\duplicates.csv
המלצות:
- השאירו את setup.iso בתיקייה מסמכים ומחקו את שני העותקים שלו בהורדות, וכך יתפנו 480 MB.
- ...
הבדיקה נוצרה על ידי SouliTEK · soulitek.co.il
```

### Example 2: Documents in OneDrive, files only in the cloud

`skippedCloud` is high. The report says those files were not checked. Add one recommendation: in OneDrive, mark the folder "Always keep on this device" and run the check again, only if the user wants those files checked too.

## Troubleshooting

### "running scripts is disabled on this system"

**Cause:** the command was run without `-ExecutionPolicy Bypass`.
**Solution:** run the exact command from Step 1 or Step 3.

### `SANDBOX_BLOCKED`, "Access denied", `scannedFiles` is 0, or the report doesn't open

**Cause:** the agent runs commands in a sandbox that blocks Windows system data (WMI/CIM), the user folders, the Desktop, Edge or opening files. Codex on Windows does this by default. This is not an administrator problem.
**Solution:** run the same command again outside the sandbox: request escalated permissions for it, so the user approves it once. Don't ask the user to run the command by hand. If running outside the sandbox isn't possible, say so in one line and stop.

### `partial` is true

**Cause:** the folders have so many files that the scan reached 100 seconds. The biggest files are compared first, so the groups that waste the most space are usually found.
**Solution:** nothing to fix. Say in the reply that the check is partial. If `status` is `info`, no group was found before the time ran out: say the check did not finish, not that there are no duplicates.

### Two "copies" are the same file

**Cause:** a hard link shows the same file under two names. This is rare in user folders.
**Solution:** none in the script. Deleting one name frees no space, but the other name still works, so no data is lost.

### `NO_DATA` or `STALE_DATA`

**Cause:** Step 3 ran before Step 1, or more than 2 hours after it.
**Solution:** run Step 1 again, write the recommendations again, then Step 3.

### `RECOMMENDATIONS_ENCODING`

**Cause:** the file was written in a code page that has no Hebrew, so the Hebrew turned into question marks.
**Solution:** write the file again as UTF-8 with your file-writing tool, then run Step 3 again.

### `report` ends in `.html`

**Cause:** Microsoft Edge is missing, or a company policy (`HeadlessModeEnabled`) blocks Edge from running without a window.
**Solution:** nothing to fix. The web page has the same content and can be printed to PDF from the browser.
