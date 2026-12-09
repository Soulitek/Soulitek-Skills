---
name: humanizer
description: >-
  Rewrites Hebrew text that sounds like AI wrote it, so it reads like a person
  wrote it: social posts, client emails, and website or blog text. It uses the
  signs of AI writing from the English and Hebrew Wikipedia guides (empty
  praise, "מהווה", "לא רק... אלא גם", groups of three, vague sources, "לסיכום",
  em dashes, chatbot leftovers). It keeps the writer's voice, never adds facts,
  and marks empty claims with [פרט: ...] for the writer to fill in. Returns the
  new text, a short list of what changed, and what is missing. Use only when
  the user asks, for example "תעשה את זה אנושי", "תעשה את הטקסט הזה אנושי",
  "נשמע כמו AI?", "תוריד מזה את הריח של AI", "humanize this", or /humanizer.
  Hebrew text only.
license: MIT
compatibility: >-
  Any agent that can read files. Needs no terminal, no internet and no extra
  tools.
metadata:
  author: SouliTEK
  url: https://soulitek.co.il
---

# Humanizer

Rewrites Hebrew text that sounds like AI wrote it. It is for social posts, client emails, and website or blog text. The signs come from Wikipedia's guides to AI writing, in English and in Hebrew. Made by SouliTEK (soulitek.co.il).

## Why it works this way

- **Content before words.** Both Wikipedia pages say the main problem with AI text is that specific facts turn into empty, generic praise. Changing words and removing dashes is not enough, and it only makes the text harder to spot. So the skill fixes the content first.
- **No new facts.** Every fact in the result must already be in the original: every number, name, product, place, time, benefit, promise and example. When a sentence is empty and the original gives no fact to fill it, the skill marks it `[פרט: ...]` for the writer. A text that sounds better but says something the writer never said is a failed rewrite.
- **The writer's voice stays.** Register (formal or casual), person and gender (אתה, את, אתם, אתן), and the writer's own habits stay as they are.
- **Signs only from Wikipedia.** The full list is in `references/signs-he.md`, in Hebrew, with how to fix each sign.

## Instructions

### Step 1: Read the catalogue

Read `references/signs-he.md` (in this skill's folder) in full before you start. Section 5 says what is *not* a sign. Read it too.

### Step 2: Know the text

- **Language.** If the text is not Hebrew, say that this skill handles Hebrew text only, and stop.
- **Text type:** social post, email, or web text (website page, article, blog). If it is not clear, infer it from the form and say which type you used.
- **Voice:**
  - Register: formal or casual.
  - The reader's person and gender: אתה, את, אתם or אתן.
  - The writer's person and gender: "אני שמח" or "אני שמחה", "אנחנו".
- **Writer's habits** that you keep exactly as they are:
  - A space or a maqaf before English words ("ב Claude Code" or "ב-Claude Code").
  - Numbers written as digits or as words.
  - Product and company names in English.

### Step 3: Find the signs

Read the text against every section of the catalogue. Write down each sign you find, with its catalogue number (for example 1.1, 2.2, 3.1).

If you find no signs, or only 1 or 2 single signs, the text already reads human. Fix only those signs, and say so at the top of the answer. Do not rewrite a text that is fine.

If the user asks whether the text sounds like AI, answer with the signs you found. Never say that the text was or was not written by AI. Then give the rewrite.

### Step 4: Rewrite

Go paragraph by paragraph, to the end of the text. A long text gets the same care in its last section as in its first. Keep every section and every sentence that has real content.

**Change only sentences that contain a sign.** Leave every other sentence word for word, even if you would write it differently.

Work in this order.

1. **Content** (catalogue sections 1 and 4):
   - Replace empty praise with the fact that the text gives.
   - If the text gives no fact, keep one short, plain sentence and add `[פרט: <the question the writer must answer>]`.
   - Delete chatbot leftovers (4.1). In an email, a line in which the writer speaks to the email's reader ("מקווה שזה עוזר", "אם תרצי, אשלח הצעת מחיר") is part of the email. It stays.
2. **Structure** (section 2): "לא רק... אלא גם", "Y ולא X", groups of three, "חשוב לציין", "מהווה".
3. **Style** (section 3): follow the table below.
4. **Words** (2.6 and 2.8): replace AI words with plain words, and remove empty adjectives.

Rules while rewriting:

- **Do not add anything the original does not say.** That includes examples ("מהבית או מהטלפון"), benefits, promises ("לא נעלמים אחרי ההתקנה"), threats ("גם אחרי מתקפת כופרה"), numbers, places and time frames. If the sentence feels thin without them, use a `[פרט: ...]` marker.
- **Vague sources** ("מומחים סבורים ש...", "על פי הערכות בענף"): never turn them into a flat statement of fact. Keep the claim and put `[פרט: מי אמר? מקור?]` right after it, or, if the writer clearly holds the view, write it as the writer's view in the writer's own person ("לדעתי" or "לדעתנו").
- **Specific facts stay word for word**: a named source with a year and a number, product names, prices, dates.
- **Keep the meaning, the offer and the call to action.** The text may get shorter. Do not drop a sentence that holds real information.
- **Do not trade one sign for another.** Don't replace "לא רק X אלא גם Y" with "זה לא X, זה Y" or "X ולא Y". Write X and Y as two plain statements.
- **No em dash (—) anywhere in the result.** Do not replace it with an en dash (–) or a spaced hyphen ( - ). Those are the same sign.
- **Technical terms are not signs.** "עדכון קריטי", "פגיעות קריטית" and product names stay.
- If a heading or section exists only to sum up or to praise (for example "לסיכום", "אתגרים והזדמנויות"), remove the heading. Keep any sentence in it that has real content, such as the call to action.

| | Social post | Email | Web text |
|---|---|---|---|
| Emoji | Up to 3, not on every line, no emoji twice | None | None |
| Bold | None | None | None (headings are fine) |
| Lists | Up to 3 short lines, no bold "header:" | Sentences, or a plain list with no "header:" lines | Sentences, or a plain list with no bold "header:" lines |
| Markdown symbols (`**`, `##`, `---`) | None | None | Headings only, and only if the page will show them as headings |
| Em dash (—), or – used in its place | None | None | None |

### Step 5: Check the result

Before you answer, check:

1. **Catalogue:** read the result against the catalogue again. Fix any sign that is still there, or any new sign you added.
2. **Facts:** for each sentence in the result, find the sentence in the original that it comes from. Any detail that is not in that original sentence is an invented fact, even a small one: what, where, how, with what, how often, for whom (for example "עובדים יחד" that became "עובדים יחד על אותם קבצים"). Delete it, or turn it into a `[פרט: ...]` marker.
3. **Voice:** check the person and gender of every verb and pronoun for the reader and the writer. Check that the register is the same.
4. **Habits:** check that spacing before English words, numbers and names are unchanged.
5. **Formatting:** check the table for this text type.

### Step 6: Answer

Write the answer in Hebrew, in this format:

```
<the rewritten text>

---
**מה תיקנתי**
- <sign name> (<catalogue number>): <what changed, in a few words>

**מה חסר**
- [פרט: ...]: <what the writer needs to add>
```

- "מה תיקנתי" has at most 7 lines. Put repeated cases of one sign on the same line.
- "מה חסר" lists every `[פרט: ...]` marker in the text, in order. If there are none, write "אין".
- If the text already read human (Step 3), start with one line, for example: "הטקסט כבר נשמע אנושי. מצאתי רק 2 סימנים קטנים ותיקנתי אותם."

## Example

Original (social post):

> סדנת הסייבר שלנו, שנמשכת שלוש שעות, מהווה ציון דרך משמעותי עבור כל צוות — חוויה מעשירה, מעמיקה ומעצימה. 🚀🚀

Result:

> סדנת הסייבר שלנו נמשכת שלוש שעות. [פרט: מה הצוות יודע לעשות אחרי הסדנה?] 🚀

Changes: "מהווה ציון דרך" (1.1) was empty, so it became a marker. The group of three (2.4), the em dash (3.1) and the repeated emoji (3.4) were removed. The fact (three hours) stayed.

## Sources

- [Wikipedia:Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing) (English Wikipedia)
- [ויקיפדיה:סימנים לכתיבה מבוססת בינה מלאכותית](https://he.wikipedia.org/wiki/ויקיפדיה:סימנים_לכתיבה_מבוססת_בינה_מלאכותית) (Hebrew Wikipedia)

Both pages are by Wikipedia contributors, under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). This skill adapts them: it describes the signs in its own words, adapts them to Hebrew, and quotes only short examples.
