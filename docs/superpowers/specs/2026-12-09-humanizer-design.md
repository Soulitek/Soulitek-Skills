# Humanizer skill: short design

Date: 2026-12-09. Size: a small change (one new skill, no code).

## Intent

A skill that takes Hebrew text written by AI and rewrites it so it reads like a person wrote it. It is for SouliTEK's social posts, client emails, and website or blog text. The list of AI signs comes from Wikipedia's guides to spotting AI writing:

- English: https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing
- Hebrew: https://he.wikipedia.org/wiki/ויקיפדיה:סימנים_לכתיבה_מבוססת_בינה_מלאכותית

Both pages warn that swapping words alone is not enough. The real problem is that specific facts turn into empty, generic praise. So the skill fixes content as well as wording, and it never invents facts.

## Goals

- Hebrew text only.
- Output: the rewritten text, then a short list of the main signs it fixed.
- Keep the writer's voice: register (formal or casual) and person (אתה, את or אתם) stay the same.
- Empty claims it can't make specific: keep a short version with the marker `[פרט: ...]`, and list all the markers at the end.
- Emoji, bold and lists depend on the text type. A social post keeps a few emoji and short lists. Emails and web text lose emoji, and bold-header lists become normal sentences.
- Starts only when the user asks: "תעשה את זה אנושי", "נשמע כמו AI?", "humanize", `/humanizer`.

## Non-goals

- English text.
- Wikipedia-only signs: wiki code, citations and DOIs, edit summaries, categories, "ראו גם".
- An AI-detection score, or a claim that text is or is not AI.
- Hebrew signs that are not on the two Wikipedia pages (user's choice).

## Anti-goals (a failure even if it runs)

- Inventing facts, numbers, names or sources to replace empty claims.
- Only cosmetic changes: swapping words and removing dashes while the empty content stays.
- Changing the meaning, the offer, or the call to action of the text.

## Approaches

- A. One `SKILL.md` that holds everything. Simplest, but long, and the full list loads on every run.
- **B. Chosen:** `SKILL.md` holds only the steps, and `references/signs-he.md` holds the sign catalogue. Easy to read and update, and no code.
- C. B plus a PowerShell phrase scanner. Consistent for exact phrases, but most signs are about structure and meaning, which a script can't catch. More code, and it pushes the skill toward cosmetic fixes.

The user picked B.

## Files

```
skills/humanizer/
  SKILL.md              steps, in English (repo convention)
  SKILL_HE.md           the same steps, in Hebrew
  metadata.json         same shape as the other skills
  agents/openai.yaml    Codex interface entry
  references/signs-he.md  the Hebrew sign catalogue
README.md, README.en.md  add one row to the skills table
```

## Steps in SKILL.md

1. Find the text type (post, email or web) and the voice (register and person).
2. Scan the text against `references/signs-he.md`.
3. Rewrite: fix content first (empty claims become specific, or get a marker), then structure, then wording and punctuation.
4. Check the result again against the catalogue, and check that no facts were added and the meaning did not change.
5. Return the text, then a short list of what changed and the open `[פרט: ...]` markers.

## Catalogue (references/signs-he.md)

Grouped like the Wikipedia pages: content, language, style, and chatbot leftovers. For each sign: what it is, short Hebrew examples, how to fix it, and the source (he or en page). The sources are:

- The Hebrew page's phrase lists: importance inflation, promotional words, "חשוב לציין", fake connective verbs, "לסיכום" endings, the challenges formula, "לא רק… אלא גם", groups of three, vague sources, synonym cycling, too many adjectives, bold, lists, emoji, em dashes (a strong sign in Hebrew), "missing information" hedges, and placeholders.
- English-page signs that also appear in Hebrew, written as Hebrew patterns: "serves as" (מהווה, משמש כ), trailing "-ing" analysis clauses, vague connection ("קשור ל" in place of the real fact), "Y rather than X", chatbot leftovers ("מקווה שזה עוזר", "רוצה שאכין גם…?"), and knowledge-cutoff lines.
- Caveats from both pages: one sign alone is weak, and some phrases are normal in human Hebrew.

## Licensing

The repo is MIT and Wikipedia is CC BY-SA. Sign descriptions are written in my own words, only short phrase examples are kept, and both pages are credited with links.

## Left to the builder

The exact wording of each catalogue entry and each fix line, and the trigger phrases in `description`.
