<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-white.png">
  <img src="docs/logo-dark.png" alt="SouliTEK" width="380">
</picture>

<h1>SouliTEK Skills</h1>

<h3>Skills and mods for Claude Code and Codex</h3>

<p><a href="README.md">עברית</a> · <b>English</b></p>

<p>
<a href="https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip"><img src="https://img.shields.io/badge/Download-SouliTEK--Skills.zip-05E5BA?style=flat-square&logo=github&logoColor=white" alt="Download"></a>
<a href="https://soulitek.co.il"><img src="https://img.shields.io/badge/soulitek.co.il-website-1A5FC9?style=flat-square" alt="soulitek.co.il"></a>
<a href="https://github.com/Soulitek/Soulitek-Skills/releases"><img src="https://img.shields.io/badge/Releases-all%20versions-1A5FC9?style=flat-square" alt="Releases"></a>
</p>

<p>
<a href="LICENSE"><img src="https://img.shields.io/github/license/Soulitek/Soulitek-Skills?label=License" alt="License"></a>
<a href="https://soulitek.co.il"><img src="https://img.shields.io/badge/made%20by-SouliTEK-05E5BA" alt="Made by SouliTEK"></a>
<img src="https://img.shields.io/badge/platform-Windows-0078D4" alt="Windows">
</p>

<p>
<img src="https://img.shields.io/badge/Claude%20Code-supported-D97757?style=for-the-badge&logo=claude&logoColor=white" alt="Claude Code">
<img src="https://img.shields.io/badge/Codex-supported-111111?style=for-the-badge" alt="Codex">
</p>

</div>
<br>

A **skill** teaches the AI agent one task. You start it with a normal sentence in the chat. Works in Claude Code and Codex.<br>
A **mod** changes the Claude Code interface. Works in Claude Code only.

## 💻 Computer checks

Each check runs a script that reads data from Windows, and the agent writes recommendations. At the end, a Hebrew PDF report opens and is saved to the Desktop.

| Skill | What it checks | What to tell the agent |
|---|---|---|
| 💻&nbsp;[Laptop&nbsp;Check](skills/laptop-check) | Battery, disks, Windows license and warranty. Good before you buy a laptop. | Check this laptop |
| 🛡️&nbsp;[Security&nbsp;Check](skills/security-check) | Encryption, antivirus, firewall, updates, CVEs and backup. Gives a security score. | Check the security of this computer |
| 🗂️&nbsp;[Duplicate&nbsp;Check](skills/duplicate-check) | Duplicate files by content, and how much space they take. Deletes nothing. | Find duplicate files on this computer |

Needs: Windows 10 or 11 and Microsoft Edge.

<details>
<summary><b>💻 Laptop Check: details</b></summary>

- Checks: battery health, disk health and wear, the Windows license and its type, when Windows was installed, and the serial number with a link to the warranty check.
- The report has no user name, computer name or list of programs, because it is meant to be shown to others.
- Changes nothing, because a laptop on sale still belongs to the seller.

</details>

<details>
<summary><b>🛡️ Security Check: details</b></summary>

- Checks: BitLocker encryption, antivirus, firewall, Windows updates, unfixed CVEs (and which of them attackers exploit now), Secure Boot and TPM, how many accounts are administrators, and backup in OneDrive or File History.
- Gives a security score from 0 to 100.
- Needs internet for the CVE check. It sends only the Windows version name.
- Changes no setting. You decide what to fix.

</details>

<details>
<summary><b>🗂️ Duplicate Check: details</b></summary>

- Scans Desktop, Documents, Downloads, Pictures, Videos and Music.
- Finds duplicates by content, even when the names differ. Checks only files of 1MB and up.
- Skips program folders (such as `node_modules`) and OneDrive files that are only in the cloud.
- Stops after 100 seconds. If it did not finish, the report says the check is partial.
- The report shows the 20 biggest groups and which copy to keep. A full list is saved in a CSV file.
- Never deletes or moves a file. You decide what to delete.

</details>

## ✍️ Writing

| Skill | What it does | What to tell the agent |
|---|---|---|
| ✍️&nbsp;[Humanizer](skills/humanizer) | Rewrites Hebrew text that sounds like AI. Keeps your voice, adds no facts, and marks what is missing with [פרט: ...]. | תעשה את הטקסט הזה אנושי |

Needs no script, terminal or internet.

**Before and after examples:**

Three examples from the skill's tests. Each one shows the original, a text written by AI, and the result with the skill. The post also shows an AI rewrite without the skill. Without the skill, the AI makes up facts so the text sounds good. The skill keeps only what you wrote, and marks what you need to fill in with [פרט: ...].

<details>
<summary><b>Social post</b></summary>

**Original (AI):**

> 🚀 \*\*המעבר לענן: לא רק טכנולוגיה, אלא גם שינוי תפיסה\*\* 🚀
>
> המעבר של המשרד שלכם ל-Microsoft 365 מהווה ציון דרך משמעותי בדרך לעבודה חכמה יותר — ולא בכדי.
>
> ✅ \*\*גמישות:\*\* עובדים מכל מקום, בכל זמן ומכל מכשיר.<br>
> ✅ \*\*אבטחה:\*\* הגנה מתקדמת, חכמה ומקיפה על המידע שלכם.<br>
> ✅ \*\*שיתוף פעולה:\*\* צוותים שעובדים יחד בצורה חלקה, יעילה ופשוטה.
>
> ב-SouliTEK אנחנו מלווים עסקים בתהליך הזה, ומבינים שמדובר לא רק במעבר טכני — אלא במסע שמשקף את הצמיחה של העסק שלכם ומדגיש את החשיבות של חדשנות.
>
> רוצים לשמוע עוד? 🚀

**Without the skill:** the AI added facts that were not in the original, such as "מהבית, מהלקוח או מהטלפון" and "לא נעלמים אחרי ההעברה", and kept "לא רק".

> המעבר ל-Microsoft 365 הוא לא רק החלפת תוכנה. הוא משנה את הדרך שבה המשרד עובד.
>
> אחרי המעבר, העובדים יכולים לפתוח את הקבצים שלהם מהבית, מהלקוח או מהטלפון, בלי לחפש מי שמר מה ובאיזו גרסה. המידע מוגן יותר, כי ההגדרות והעדכונים מנוהלים במקום אחד. וכשכמה אנשים עובדים על אותו מסמך, כולם רואים את אותה גרסה.
>
> ב-SouliTEK אנחנו מלווים עסקים בדרך הזו מההתחלה ועד שהכול עובד. לא נעלמים אחרי ההעברה.
>
> רוצים לבדוק אם זה מתאים לכם? תכתבו לנו.

**With the skill:** every sign is gone, no fact was added, and the empty spots are marked for you to fill in.

> המעבר לענן
>
> המעבר של המשרד שלכם ל-Microsoft 365. [פרט: מה השתנה בפועל אצל לקוח אחרי המעבר?]
>
> עובדים מכל מקום ומכל מכשיר.<br>
> הגנה על המידע שלכם. [פרט: איזו הגנה בדיוק?]<br>
> צוותים שעובדים יחד.
>
> ב-SouliTEK אנחנו מלווים עסקים בתהליך הזה. [פרט: איך נראה הליווי?]
>
> רוצים לשמוע עוד? 🚀

</details>

<details>
<summary><b>Client email</b></summary>

**Original (AI):**

> שלום מיכל,
>
> תודה רבה על הפנייה שלך! אני שמח לעדכן אותך לגבי מצב הגיבויים במשרד.
>
> חשוב לציין כי מערכת הגיבוי הנוכחית שלך ממלאת תפקיד מכריע בהגנה על המידע העסקי. על פי הערכות בענף, רוב העסקים הקטנים שחווים אובדן מידע מתקשים להתאושש.
>
> \*\*מה בדקנו:\*\*
> - \*\*גיבוי ענן:\*\* פועל כסדרו ומגבה כל לילה.
> - \*\*גיבוי מקומי:\*\* הדיסק החיצוני מלא ב-92% ודורש החלפה.
> - \*\*בדיקת שחזור:\*\* לא בוצעה בחודשים האחרונים.
>
> לסיכום, המצב הכללי טוב, אך כדאי שתשקלי להחליף את הדיסק החיצוני בהקדם ולקבוע בדיקת שחזור — צעד קטן שמבטיח שקט נפשי גדול.
>
> מקווה שזה עוזר! אם תרצי, אוכל להכין לך גם הצעת מחיר לדיסק חדש.
>
> בברכה,<br>
> איתן

**With the skill:** "חשוב לציין", "תפקיד מכריע", "לסיכום", the bold-header list and the em dash are gone. The female voice (שלך, תשקלי, תרצי) and the closing lines to Michal stay. The claim with no source is marked.

> שלום מיכל,
>
> תודה רבה על הפנייה שלך! אני שמח לעדכן אותך לגבי מצב הגיבויים במשרד.
>
> מערכת הגיבוי הנוכחית שלך מגנה על המידע העסקי. רוב העסקים הקטנים שחווים אובדן מידע מתקשים להתאושש. [פרט: מי אמר? מקור?]
>
> בדקנו שלושה דברים. גיבוי הענן פועל כסדרו ומגבה כל לילה. בגיבוי המקומי, הדיסק החיצוני מלא ב-92% ודורש החלפה. בדיקת שחזור לא בוצעה בחודשים האחרונים.
>
> המצב הכללי טוב, אך כדאי שתשקלי להחליף את הדיסק החיצוני בהקדם ולקבוע בדיקת שחזור.
>
> מקווה שזה עוזר! אם תרצי, אוכל להכין לך גם הצעת מחיר לדיסק חדש.
>
> בברכה,<br>
> איתן

</details>

<details>
<summary><b>Security update post</b></summary>

**Original (AI):**

> 🔐 \*\*עדכון קריטי ל-Windows: אל תדחו אותו!\*\* 🔐
>
> אתמול Microsoft שחררה עדכון קריטי שסוגר את CVE-2026-21345 – פרצה שמאפשרת לתוקף להשתלט על המחשב מרחוק.
>
> אני ממליץ להתקין אותו עוד היום. מומחים רבים טוענים שרוב הפריצות לעסקים קטנים מתחילות בעדכון שלא הותקן.
>
> זה לא רק עניין של אבטחה – זה עניין של שקט נפשי, רציפות עסקית וביטחון.
>
> ✅ פותחים את Windows Update<br>
> ✅ לוחצים על "בדוק אם יש עדכונים"<br>
> ✅ מפעילים מחדש
>
> רוצים שאבדוק לכם את המחשבים? 💬

**With the skill:** "עדכון קריטי" and the CVE number stay as written, because they are technical terms. The dashes became periods, the repeated ✅ came off, and the group of three got shorter.

> 🔐 עדכון קריטי ל-Windows: אל תדחו אותו!
>
> אתמול Microsoft שחררה עדכון קריטי שסוגר את CVE-2026-21345. זו פרצה שמאפשרת לתוקף להשתלט על המחשב מרחוק.
>
> אני ממליץ להתקין אותו עוד היום. מומחים רבים טוענים שרוב הפריצות לעסקים קטנים מתחילות בעדכון שלא הותקן. [פרט: מי אמר? מקור?]
>
> זה עניין של שקט נפשי ורציפות עסקית. [פרט: מה עסק קטן מפסיד כשמחשב נפרץ?]
>
> פותחים את Windows Update<br>
> לוחצים על "בדוק אם יש עדכונים"<br>
> מפעילים מחדש
>
> רוצים שאבדוק לכם את המחשבים? 💬

</details>


## 🧩 Mods for Claude Code

| Mod | What it does |
|---|---|
| 📊&nbsp;[Usage&nbsp;Bar](mods/usage-bar) | A bar above the prompt box: context used, the 5-hour and 7-day limits, and estimated cost. |

<img src="docs/usage-bar.png" alt="Usage Bar" width="600">

<details>
<summary><b>📊 Usage Bar: details</b></summary>

- Each bar is green, yellow from 60% and red from 85%.
- Buttons: **Go** continues with the recommendations, **Summary** asks for a short summary, **HE/EN** turns on Hebrew answers in all sessions, **Doctor** runs `/doctor`.
- If the session folder is inside a folder named `Clients`, the bar shows the client name.
- Keeps one setting (HE/EN) on your computer, and sends no data anywhere.

</details>

## 🚀 Install

**Skills:** Open any folder in the Claude app on the Code tab, or in Codex, and send:

```
Install the SouliTEK skills from https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip into this folder
```

Then tell the agent the request from the table.

**Mods:** At the prompt of a Claude Code session in a terminal:

```
/plugin install usage-bar --marketplace Soulitek/Soulitek-Skills
```

In the Claude app: click + next to the prompt box, then Plugins, Add marketplace with `Soulitek/Soulitek-Skills`, then Add plugin.

<details>
<summary><b>Manual install of skills</b></summary>

Download [SouliTEK-Skills.zip](https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip), choose "Extract All", and open the SouliTEK-Skills folder on the Code tab or in Codex.

For an existing project, copy the skill folder to the same place in the project: for Claude Code from `.claude\skills`, for Codex from `.agents\skills`.

</details>

## 🗑️ Uninstall

The skills are only files in a folder. They install no program in Windows and change no settings, so deleting the files removes them.

**One skill:** delete the skill's folder, for example `duplicate-check`, from `.claude\skills` and from `.agents\skills` in the folder where you installed them.

**All skills:** if you installed them into a SouliTEK-Skills folder, delete the whole folder. If you installed them into an existing project, delete only the `laptop-check`, `security-check`, `duplicate-check` and `humanizer` folders from `.claude\skills` and from `.agents\skills`.

You can also ask the agent in the chat:

```
Delete the SouliTEK skills from this folder
```

**What the checks leave behind:** each check keeps work files in the folder where it ran (`.laptop-check`, `.security-check`, `.duplicate-check`), and a PDF report on the Desktop. They are not deleted with the skills, and you can delete them by hand.

**The mod:** in a terminal session:

```
/plugin uninstall usage-bar@soulitek-skills
```

In the Claude app: click + next to the prompt box, then Plugins, and remove Usage Bar. To also remove the marketplace:

```
/plugin marketplace remove soulitek-skills
```

## 🔒 Privacy

- We at SouliTEK collect no data.
- The skills change no settings and delete no files. They write only their own work files and the report.
- The report is saved only on your computer.
- The results go only to the AI agent you work with, like anything else in your chat.

---

<p align="center">Made by SouliTEK · <a href="https://soulitek.co.il">soulitek.co.il</a> · MIT License</p>
