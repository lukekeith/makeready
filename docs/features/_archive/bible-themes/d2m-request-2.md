# bible-themes — d2m request 2 (final-review fixes to the views d2m built)

Branch `builder/bible-themes`. Follows `d2m-request.md` (change cmxlh2hus0001v0f5hpo3oak9, carried as 92eadb8c). The final
whole-branch review found these in the d2m-built views; the app-side fixes are made separately. Spec: `SPEC.md` (D1, D3, D9, D10).
Design values: `docs/features/lesson-themes/design-proof.html` `zoneStyle()` :1055-1064 (× k = 440/393).

## 1. Citation pairing follows roles, the way the writer stores it (D9) — `FlowThemeStyle.citationIndexes`
Today any non-scripture, non-spacer neighbour counts as a citation, the one above preferred; the player/thumbnail feed no
spacers while the editor does. Change the input to the blocks' **kind and role** (spacers included, from every caller):
a citation is a `text` block whose `role == "citation"`; for each scripture block in page order, its citation is the
unclaimed citation directly before it, else directly after it (exactly the app writer `BibleTheming.ordered`). Body text is
never drawn as a citation. Editor, player, thumbnail and card get the same answer for the same blocks.

## 2. A themed citation keeps the leader's font, size and colour (D10) — `FlowThemeCitation`
Draw the citation from the block's **stored** font, size and colour (the app writes the theme's values there on apply; a
leader's edit then shows). Only case/tracking (`citeSmallCaps`), the badge capsule (fill `accent`, text `badgeInk`) and the band
treatment stay render-only.

## 3. The proof's content zone (D1) — new `FlowThemeStyle.zone`
Add `zone: FlowThemeStyle.Zone?` — `struct Zone: Equatable, Sendable { var top, bottom, left, right: CGFloat }`, insets in page
units (440 wide), nil = today's layout. The app fills it from `zoneStyle()` × k: top 118 (band 160, split 852·0.42+30,
rule/tab ≥140, cross ≥160, frame/corners ≥126), bottom 112 (frame/corners 126), left `pad` or 28 (frame/corners ≥40), right 28
(frame/corners 40). On a themed page the block stack lays out inside the zone in the first 956-unit band (short/medium centred,
long/passage from its top), instead of the uniform `padding` + citation top. Scroll's passage starts below its band; Summit
panel's text sits inside the split.

## 4. Overflow scrolls on every tier; Edit keeps its scrolling (house rule 4, D3) — `ActivitiesEditorScreen` ~:1650, :2574
- In **Edit**, keep the pre-theme rule (`isPaged || isTallPage`) so the open block still scrolls above the keyboard (§41.7).
- In **Preview** (and neighbours), as in the player: a page scrolls **only when its content overflows**, on any tier; the
  fade mask only on the passage tier (`scrolls`). A page that fits never scrolls. Editor Preview and player agree.
- Drop the unused `unit` parameter of `themedOverflows(unit:)`.

## 5. Drop cap with quote marks (Editorial, one verse) — C-092 `CanvasTextObject` ~:710, :716
The opening “ goes into the drop cap with the first letter (the proof's `::first-letter` takes it), so the marks balance.

Please keep the existing names; add only `Zone`/`zone` and change `citationIndexes`' input as above (say the new signature).
Under the builder agent walk, the agent walk stands in for the owner's screen approval; please capture every changed state.
