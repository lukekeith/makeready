# lesson-themes — program
> tier: program · no ticket · design proof: https://claude.ai/artifact/Pn9zCtQCsdGdRdBqUN3dsE (v5), committed as `design-proof.html` (the normative values for every design)

## Overview

Leaders spend too long styling lesson pages one text at a time, and the results look homemade. This
program gives every cover, text page and Bible page a **ready-made design**: a leader picks one from
a tall sheet of live previews, swaps the background image if they want, and is done. Each design owns
its fonts, sizes, colours, shapes and layout; a leader may change only the font family, size and
colour of the texts they write (owner, 2026-12-12: "because the designs are opinionated in terms of
the elements, the only controls the user should have are the changing the font size, font color, and
font family").

The designs are the ones in the proof (v5), approved by the owner on 2026-12-12 ("I love all the
designs in the artifact, so don't change those"): **18 cover designs**, **25 text themes** and **25
Bible themes** (each list opens with *Blank slate*), in five families: solid colour, full photo, photo
with a shape, colourised photo (a colour wash at ~80% over the photo) and gradient. Each proof card
copies a reference like `bible/psalter` — those ids are the design ids.

Production shaped the text and Bible themes (read-only query, 2026-12-12): 269 text pages, each one
text box (161 still empty; 59 ≤120 characters, 31 ≤350, 19 longer, max 767); 227 Bible pages (median
3 verses / 353 characters, 90% ≤10 verses, max 40). So a theme is applied to whatever is already on
the page and **re-adapts to how much there is**.

Brainstorm record: `.builder/lesson-themes/brainstorm.md` (21 settled branches).

## Children

| # | Feature (folder) | Size | Apps | One line | Depends on |
|---|---|---|---|---|---|
| 1 | cover-designs | lg | server+iphone | A leader opens a lesson cover, taps Design, picks one of 18 finished covers from a tall sheet of live previews, swaps its starter photo or colour, turns the date line and subtitle on or off, picks the date line's format (Day 1 · Jun 5 · Sunday · 2026 · Mar 2026), and is done; old top/bottom covers move to Numeral/Band | — |
| 2 | text-themes | lg | server+iphone | A leader editing a text page taps the new Theme button, picks one of 25 themes (or Blank slate) from the same sheet, and the text already on the page is restyled and re-laid out — at display size for a short line, reading size for a long note — and stays fitted as they keep typing | 1 |
| 3 | bible-themes | md | server+iphone | A leader editing a Bible page taps Theme and picks one of 25 Bible themes (or Blank slate); the passage and its reference are restyled — verse numbers, reference placement and size chosen for 1, a few or many verses | 2 |

Order: **cover-designs** first — it builds the theme sheet, the server's starter-photo set and the
design-id contract the later two reuse. **text-themes** adds the content-adaptive engine (size tiers
from the amount of text) and the stored-theme re-adapt; **bible-themes** reuses that engine with
verse-aware tiers, so it follows text-themes.

## Shared decisions

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| P1 | The designs | Exactly the proof v5 set, unchanged; changes come by the copied reference (`cover/…`, `text/…`, `bible/…`) | Luke 2026-12-12 |
| P2 | What a leader may change | Font family, size and colour of the texts they write (cover: title, subtitle; text page: its text; Bible page: passage and reference), always starting on the design's own. Shapes, positions, layout and shape colours belong to the design; no move, rotate or effects on a themed page | Luke 2026-12-12 |
| P3 | Applying a design | Resets fonts, sizes and colours (and cover toggles) to the design's own and moves text into the design's layout (hand placement and rotation reset). The background image and its wash are kept unless the design sets its own starter (solid designs start on their colour) | Luke 2026-12-12 |
| P4 | The picker | One tall sheet with a vertically scrolling grid of live previews of the page being edited; *Blank slate* first (text and Bible) removes all styling; tap applies live, Done closes. Opened by the Design/Theme button in the bottom-left editing controls | Luke 2026-12-12 |
| P5 | Re-adapting | A page stores its design id; size and layout re-resolve from the content whenever it changes. The resolved styles are also written into the document on save, so a released app build still shows the text and background (it misses only the shapes) | Luke 2026-12-12 |
| P6 | Starter photos | Licensed look-alikes of the owner's mountain / lake / night-sky references (Unsplash or Pexels licence), stored once server-side as a platform stock set every organisation can use and the player can load. The owner's reference images are never shipped | Luke 2026-12-12 |
| P7 | Released builds | The iPhone app ships before any server migration rewrites stored designs; until a leader updates, an old build shows the fallback page for a cover design it can't read | Luke 2026-12-12 |
| P8 | Who else draws these pages | Any surface that renders a lesson page (the iPhone editor and preview, and the member viewer being built in `member-experience`) renders by design id from the same contract; child 1 freezes that contract and member-experience codes against it | (assumed at spec) 2026-12-12 |
| P9 | d2m views | Every MakeReadyUI view these children change (CoverPage, CoverThemePicker, the editor screen, the new sheet) goes through `request_project_change`; design specs are passed as committed references, never pasted | (assumed at spec) 2026-12-12 |

## Out of scope

- The web client's editors (iPhone is primary; owner rule).
- Leader-made or saved custom themes; sharing themes between organisations.
- Themes for video, poll, write and YouTube pages.
- A lesson-wide theme applied to every page at once.
- Shipping the owner's reference photos (licensing).
