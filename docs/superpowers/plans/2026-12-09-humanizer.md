# Humanizer Skill Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Hebrew `humanizer` skill to Soulitek-Skills. It rewrites AI-sounding Hebrew posts, emails and web text, using the signs from the English and Hebrew Wikipedia "signs of AI writing" pages.

**Architecture:** `SKILL.md` holds only the workflow. `references/signs-he.md` holds the sign catalogue, and the workflow tells the agent to read it. No code. The skill is tested the writing-skills way: run subagents on sample AI texts without the skill (baseline) and with it, then compare the results against fixed pass criteria.

**Tech Stack:** Markdown and YAML frontmatter (Agent Skills format), JSON metadata, Codex `agents/openai.yaml`.

**Spec:** `docs/superpowers/specs/2026-12-09-humanizer-design.md`

## Global Constraints

- Hebrew text only. The skill does not handle English input.
- Signs come only from the two Wikipedia pages. English-page signs appear only as Hebrew patterns. Wiki-only signs are left out (wiki code, citations, DOI, UTM, edit summaries, categories, "ראו גם").
- The skill never adds facts, numbers, names or sources. A claim it can't make specific gets the marker `[פרט: ...]`.
- Keep the writer's register and person (אתה, את or אתם).
- Emoji and lists: a few may stay in a social post. Email and web text get none, and bold-header lists become sentences.
- The skill starts only on request. Trigger phrases go in `description`: "תעשה את זה אנושי", "נשמע כמו AI?", "humanize", "/humanizer".
- Output: the rewritten text, then a short change list, then the open `[פרט: ...]` markers.
- Licensing: descriptions are in our own words, only short Hebrew phrase examples are quoted, and both pages are credited with links (CC BY-SA).
- Repo format: `SKILL.md` (English), `SKILL_HE.md` (Hebrew), `metadata.json`, `agents/openai.yaml`, `license: MIT`, `metadata.author: SouliTEK`, `metadata.url: https://soulitek.co.il`.
- Commit only when the user says so.

## Review Focus

1. **Text that is already human** (no signs or very few): the skill should change little and say that it found few signs, not rewrite everything.
2. **English product names inside Hebrew** ("Microsoft 365", "ב Claude Code"): keep them, don't translate them, and keep the writer's spacing and maqaf habits.
3. **Specific, sourced claims** ("לפי דוח Verizon 2025, 68% מהפריצות…"): keep them, and don't mark them as vague attribution.
4. **Female or plural voice** (את, אתן, אתם): keep the same gender and number in every verb and pronoun after the rewrite.
5. **A long web page**: process the whole text, and list every marker, not only those in the first part.

Each line has a sample in Task 4.

---

### Task 1: Sign catalogue

**Files:**
- Create: `skills/humanizer/references/signs-he.md`

**Interfaces:**
- Produces: section headings that `SKILL.md` points to: `## 1. תוכן`, `## 2. שפה ומבנה`, `## 3. סגנון ועיצוב`, `## 4. שאריות של צ'אטבוט`, `## 5. זהירות: סימנים חלשים`. Each sign is an `###` entry with four labeled lines: `מה זה`, `דוגמאות`, `איך מתקנים`, `מקור` (`he`, `en` or `he+en`).

- [ ] **Step 1: Write the catalogue.** Cover every general sign listed in the spec's Catalogue section. Notes:
  - Em dash (—): mark it as a strong sign in Hebrew (from the he page). The fix is a comma, a period, a colon or parentheses.
  - Importance inflation: the fix is to name the concrete fact, or to add `[פרט: ...]`.
  - Section 5 lists the caveats: one sign alone is weak; "על פי דיווחים" and "נכון לתאריך" are normal when a real source or date follows; some people use bold and lists by habit.
  - Put a "מקורות" footer with both URLs and a CC BY-SA note.
- [ ] **Step 2: Check it.** Run `grep -c '^### ' skills/humanizer/references/signs-he.md`. Expected: 20 or more entries. Also confirm that every entry has the four labeled lines.

### Task 2: Workflow files

**Files:**
- Create: `skills/humanizer/SKILL.md`, `skills/humanizer/SKILL_HE.md`

**Interfaces:**
- Consumes: the section headings from Task 1.
- Produces: frontmatter `name: humanizer`, with a `description` that holds the trigger phrases from Global Constraints.

- [ ] **Step 1: Write `SKILL.md`.** Use the frontmatter shape of `skills/security-check/SKILL.md`. Sections:
  - "Why it works this way": content before words, and no invented facts.
  - "Instructions": the 5 steps from the spec, with "read `references/signs-he.md` first".
  - "Text types": the post, email and web formatting rules.
  - "Output format": a fixed template of text, `מה תיקנתי` (at most 7 lines), and `מה חסר` (the markers).
  - Steps that cover each Review Focus case.
- [ ] **Step 2: Write `SKILL_HE.md`.** The same content in Hebrew, with the same frontmatter keys.
- [ ] **Step 3: Check it.** Run `head -20` on both files. Expected: valid frontmatter, `name: humanizer`, and the trigger phrases in `description`.

### Task 3: Metadata and READMEs

**Files:**
- Create: `skills/humanizer/metadata.json`, `skills/humanizer/agents/openai.yaml`
- Modify: `README.md` and `README.en.md`, skills table (add one row each)

- [ ] **Step 1: Write the metadata.** Use the shape of `skills/security-check/metadata.json`, with `category: "writing"`, Hebrew and English tags, display names "הומניזר" and "Humanizer", and `version: "1.0.0"`.
- [ ] **Step 2: Write the Codex entry.** `openai.yaml` gets `display_name: "Humanizer by SouliTEK"` and `default_prompt: "תעשה את הטקסט הזה אנושי"`.
- [ ] **Step 3: Add the README rows.** Hebrew row: `✍️ [הומניזר](skills/humanizer)`. What it does: "מנקה סימני כתיבת AI מטקסט בעברית (לפי ויקיפדיה) ושומר על הקול שלכם". Prompt: `תעשה את הטקסט הזה אנושי`. Add a matching English row.
- [ ] **Step 4: Check it.** Run `python -c "import json;json.load(open('skills/humanizer/metadata.json',encoding='utf-8'))"`. Expected: no error.

### Task 4: Test with and without the skill

**Files:**
- Test samples: scratchpad `humanizer-tests/` (not shipped):
  - `post.txt`: social post. Emoji, "לא רק… אלא גם", "מהווה ציון דרך", "—", a group of three, and a final "רוצים לשמוע עוד? 🚀".
  - `email.txt`: client email in the female voice (את). "חשוב לציין כי", vague "על פי הערכות בענף", a bold-header list, "לסיכום", and "מקווה שזה עוזר!".
  - `web.txt`: a long service page (about 600 words). The challenges formula, a vague source, the sourced Verizon claim, "Microsoft 365", "ב Claude Code", and a "נכון לתאריך" hedge with no date.
  - `human.txt`: a short, plain email written by a person.

- [ ] **Step 1: Baseline.** For each sample, run a sonnet subagent with "make this Hebrew text sound less like AI", without the skill. Save the outputs, and note which pass criteria fail.
- [ ] **Step 2: Run with the skill.** Run the same subagents and tell each to follow `skills/humanizer/SKILL.md`.
- [ ] **Step 3: Check the pass criteria** on each with-skill output:
  - no `—`;
  - no catalogue phrase from the input is left;
  - no new number, name or source (compare with the input);
  - the person and gender are kept (`email.txt` stays את);
  - `post.txt` has at most 3 emoji, and `email.txt` and `web.txt` have 0;
  - vague claims get `[פרט: ...]` and are listed under `מה חסר`;
  - the Verizon line, "Microsoft 365" and "ב Claude Code" are unchanged;
  - `human.txt` changes little, and the output says few signs were found;
  - the output follows the template.
- [ ] **Step 4: Fix and retest.** If a criterion fails, fix the wording in `SKILL.md` or the catalogue, then repeat Step 2 for that sample only.
- [ ] **Step 5: Report.** Show the user the before and after for `post.txt`, plus the pass table. Commit only if the user says so.
