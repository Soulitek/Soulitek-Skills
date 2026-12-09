<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-white.png">
  <img src="docs/logo-dark.png" alt="SouliTEK" width="380">
</picture>

<h1>SouliTEK Skills</h1>

<h3 dir="rtl">סקילים שבודקים מחשבים, ל Claude Code ול Codex</h3>

<p><b>עברית</b> · <a href="README.en.md">English</a></p>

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

<div dir="rtl">

🔒 הסקילים רק קוראים נתונים ולא משנים כלום. אנחנו ב SouliTEK לא אוספים שום נתון, והדוח נשמר רק אצלכם במחשב. תוצאות הבדיקה מגיעות רק לסוכן ה AI שאתם עובדים איתו, כמו כל דבר אחר בשיחה איתו.

## 📋 הסקילים

| סקיל | מה הוא עושה | מה כותבים לסוכן |
|---|---|---|
| 💻&nbsp;[בדיקת&nbsp;לפטופ](skills/laptop-check) | בודק סוללה, דיסק, רישיון Windows ואחריות, מסביר כל ממצא ופותח דוח PDF עם המלצות AI. | תבדוק את הלפטופ הזה |
| 🛡️&nbsp;[בדיקת&nbsp;אבטחה](skills/security-check) | בודק הצפנה, אנטי וירוס, חומת אש, עדכוני Windows ופרצות CVE שלא תוקנו, Secure Boot ו TPM, מנהלים וגיבוי. נותן ציון אבטחה ופותח דוח PDF עם המלצות AI. | תבדוק את האבטחה של המחשב |
| 🗂️&nbsp;[בדיקת&nbsp;כפילויות](skills/duplicate-check) | מוצא קבצים כפולים בתיקיות המשתמש לפי התוכן, גם עם שמות שונים, מראה כמה מקום הם מבזבזים ופותח דוח PDF עם המלצות AI איזה עותק להשאיר. לא מוחק כלום. | תמצא קבצים כפולים במחשב |

## 🚀 התקנה

עובד באפליקציה של Claude בלשונית Code, או ב Codex. לא בצ'אט הרגיל.

1️⃣ פותחים תיקייה כלשהי בלשונית Code.

2️⃣ שולחים בצ'אט:

```
תתקין את הסקילים של SouliTEK מהקובץ https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip לתיקייה הזו
```

3️⃣ כותבים את הבקשה מהטבלה ומאשרים את הבדיקה.

## 📦 התקנה ידנית

מורידים את [SouliTEK-Skills.zip](https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip), לוחצים "חלץ הכל", ופותחים את התיקייה SouliTEK-Skills בלשונית Code או ב Codex.

לפרויקט קיים מעתיקים את תיקיית הסקיל לאותו מקום בפרויקט: ל Claude Code מתוך `.claude\skills`, ל Codex מתוך `.agents\skills`.

## 🧩 מודים

מוד משנה את הממשק של Claude Code עצמו. מודים עובדים ב Claude Code בטרמינל ובאפליקציה של Claude בלשונית Code. הם לא עובדים ב Codex.

| מוד | מה הוא עושה |
|---|---|
| 📊&nbsp;[Usage&nbsp;Bar](mods/usage-bar) | פס מעל תיבת הכתיבה: כמה מהקונטקסט נוצל, המגבלות של 5 שעות ו 7 ימים, ועלות משוערת. כפתורים: Go (ממשיך עם ההמלצות), Summary (סיכום קצר), HE/EN (תשובות בעברית בכל הסשנים) ו Doctor. |

התקנה בסשן בטרמינל:

```
/plugin install usage-bar --marketplace Soulitek/Soulitek-Skills
```

באפליקציה של Claude: לוחצים + ליד תיבת הכתיבה, Plugins, Add marketplace עם `Soulitek/Soulitek-Skills`, ואז Add plugin.

🔒 המוד שומר הגדרה אחת בלבד (HE/EN) אצלכם במחשב ולא שולח שום נתון.

## 🗑️ הסרה

הסקילים הם רק קבצים בתיקייה. הם לא מתקינים תוכנה ב Windows ולא משנים הגדרות, ולכן כדי להסיר אותם מספיק למחוק את הקבצים.

**סקיל אחד:** מוחקים את התיקייה של הסקיל, למשל `duplicate-check`, מתוך `.claude\skills` ומתוך `.agents\skills` בתיקייה שבה התקנתם.

**כל הסקילים:** אם התקנתם לתיקייה SouliTEK-Skills, מוחקים את כל התיקייה. אם התקנתם לפרויקט קיים, מוחקים מתוך `.claude\skills` ומתוך `.agents\skills` רק את התיקיות `laptop-check`, `security-check` ו `duplicate-check`.

אפשר גם לבקש מהסוכן בצ'אט:

```
תמחק את הסקילים של SouliTEK מהתיקייה הזו
```

**מה נשאר אחרי הבדיקות:** כל בדיקה שומרת קבצי עבודה בתיקייה שבה היא רצה (`.laptop-check`, `.security-check`, `.duplicate-check`), ודוח PDF בשולחן העבודה. הם לא נמחקים יחד עם הסקילים, ואפשר למחוק אותם ידנית.

**המוד:** בסשן בטרמינל:

```
/plugin uninstall usage-bar@soulitek-skills
```

באפליקציה של Claude: לוחצים + ליד תיבת הכתיבה, Plugins, ומסירים את Usage Bar. כדי להסיר גם את ה marketplace:

```
/plugin marketplace remove soulitek-skills
```

---

<p align="center">נוצר על ידי SouliTEK · <a href="https://soulitek.co.il">soulitek.co.il</a> · רישיון MIT</p>

</div>
