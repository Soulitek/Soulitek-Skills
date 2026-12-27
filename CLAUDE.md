# SouliTEK Skills

Public repo: skills for Claude Code and Codex, and mods for Claude Code. Users are small business owners in Israel, not developers.

## Layout

- `skills/<name>/`: `SKILL.md` (English), `SKILL_HE.md` (Hebrew), `metadata.json`, `agents/openai.yaml`, and `scripts/check.ps1` when the skill has a script.
- `mods/<name>/`: a Claude Code plugin, listed in `.claude-plugin/marketplace.json`.
- `README.md` (Hebrew) and `README.en.md` (English) say the same things. Change both together, and the same for `SKILL.md` and `SKILL_HE.md`.

## Rules for skills

- A new skill solves a business problem that costs money or adds risk.
- Check skills run on the user's computer, only read, and end in a Hebrew PDF report.
- Scripts run on Windows PowerShell 5.1, not only on 7. Keep `check.ps1` as UTF-8 with BOM.

## Checks

- Real test, on Windows: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests\windows-check.ps1 -OutDir <temporary folder>`. GitHub Actions runs it on every pull request that changes a skill.
- On Linux you can only check syntax with `pwsh`, and it accepts PowerShell 7 syntax that 5.1 rejects. Do not say a script works until the Windows check is green.
- Never commit or upload a report or a data folder from a real computer.

## Cloud sessions

- Work on a branch and open a pull request. Never push to `main`: users install the mod from it.
- Commit and push early. An idle session can lose files that were not pushed.
- `gh pr` and `gh issue` do not work there. Use the built-in GitHub tools or `gh api repos/Soulitek/Soulitek-Skills/...`.
