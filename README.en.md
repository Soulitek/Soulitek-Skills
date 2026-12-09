<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-white.png">
  <img src="docs/logo-dark.png" alt="SouliTEK" width="380">
</picture>

<h1>SouliTEK Skills</h1>

<h3>Skills that check computers, for Claude Code and Codex</h3>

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

🔒 The skills only read data and change nothing. We at SouliTEK collect no data, and the report is saved only on your computer. The check results go only to the AI agent you work with, like anything else in your chat with it.

## 📋 Skills

| Skill | What it does | What to tell the agent |
|---|---|---|
| 💻&nbsp;[Laptop&nbsp;Check](skills/laptop-check) | Checks the battery, disks, Windows license and warranty, explains each finding and opens a PDF report with AI recommendations. The report is in Hebrew. | Check this laptop |
| 🛡️&nbsp;[Security&nbsp;Check](skills/security-check) | Checks encryption, antivirus, firewall, Windows updates and unfixed CVEs, Secure Boot and TPM, administrators and backup. Gives a security score and opens a PDF report with AI recommendations. The report is in Hebrew. | Check the security of this computer |
| 🗂️&nbsp;[Duplicate&nbsp;Check](skills/duplicate-check) | Finds duplicate files in the user folders by content, even with different names, shows how much space they waste and opens a PDF report with AI recommendations on which copy to keep. Deletes nothing. The report is in Hebrew. | Find duplicate files on this computer |

## 🚀 Install

Works in the Claude app on the Code tab, or in Codex. Not in the regular chat.

1️⃣ Open any folder on the Code tab.

2️⃣ Send this in the chat:

```
Install the SouliTEK skills from https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip into this folder
```

3️⃣ Type the request from the table and approve the check.

## 📦 Manual install

Download [SouliTEK-Skills.zip](https://github.com/Soulitek/Soulitek-Skills/releases/latest/download/SouliTEK-Skills.zip), choose "Extract All", and open the SouliTEK-Skills folder on the Code tab or in Codex.

For an existing project, copy the skill folder to the same place in the project: for Claude Code from `.claude\skills`, for Codex from `.agents\skills`.

## 🧩 Mods

A mod changes the Claude Code interface itself. Mods work in Claude Code in a terminal and in the Claude app on the Code tab. They do not work in Codex.

| Mod | What it does |
|---|---|
| 📊&nbsp;[Usage&nbsp;Bar](mods/usage-bar) | A bar above the prompt box: context used, 5-hour and 7-day limits, and estimated cost. Buttons: Go (continue with the recommendations), Summary, HE/EN (Hebrew answers in all sessions) and Doctor. |

Install in a terminal session:

```
/plugin install usage-bar --marketplace Soulitek/Soulitek-Skills
```

In the Claude app: click + next to the prompt box, then Plugins, Add marketplace with `Soulitek/Soulitek-Skills`, then Add plugin.

🔒 The mod keeps one setting (HE/EN) on your computer and sends no data anywhere.

## 🗑️ Uninstall

The skills are only files in a folder. They install no program in Windows and change no settings, so deleting the files removes them.

**One skill:** delete the skill's folder, for example `duplicate-check`, from `.claude\skills` and from `.agents\skills` in the folder where you installed them.

**All skills:** if you installed them into a SouliTEK-Skills folder, delete the whole folder. If you installed them into an existing project, delete only the `laptop-check`, `security-check` and `duplicate-check` folders from `.claude\skills` and from `.agents\skills`.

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

---

<p align="center">Made by SouliTEK · <a href="https://soulitek.co.il">soulitek.co.il</a> · MIT License</p>
