# lesson-theme-picker — d2m request: the catalogue's lesson lists, the new covers and their drawings

Feature spec: `docs/features/lesson-theme-picker/SPEC.md` (this branch). The server half is built and its contract is
frozen (2026-12-17): `GET /api/design-catalogue` now serves 34 cover designs, 100 lesson themes and 200 lesson-only
text and Bible entries. This request asks d2m to make the phone's d2m-owned catalogue code read them and draw the ten
new covers. No screen changes its layout here.

Subjects: the catalogue decoding (`MakeReadyUI/DesignCatalogue.swift`), C-175 `TextTheme` (`TextTheme.swift`),
`FlowThemeStyle.swift` (`BibleTheme.named`), C-173 `CoverPage` (`CoverPage.swift`), `LineArtLibrary.swift`.

## What to produce

- `DesignCatalogue.lessonThemes`, `lessonTextThemes`, `lessonBibleThemes` — **required** when decoding, empty by default
  in the memberwise init and in `builtIn`.
- `LessonThemeEntry` — `id`, `name`, `group`, `look`, `purpose` (wire key `for`), `tags` (`topic`, `season`, `use`, each
  a list of strings), `palette` (`base`, `ink`, `accent`, `font`), `cover` (`design`, optional `stockId` and `tone`),
  `text`, `bible`, `poll.ground`, `write.ground`, `youtube.ground`. Public, `Codable`, `Equatable`, `Identifiable`.
- `DesignCatalogue.lessonTheme(_:)` — an optional id in, the entry or nil out.
- `TextTheme.named(_:in:)` and `BibleTheme.named(_:in:)` — unchanged signatures; each also searches the lesson list of
  **its own kind** after its own list (text and Bible share `lt-` ids, so the lists are never mixed).
- `CoverDesignEntry.block` (optional: `top`, `align`, optional `right`) and `lineArtMore` (optional drawings, the same
  shape as `lineArt`).
- `LineArtLibrary.drawings` gains `chalice`, `wheat`, `spring`, `lighthouse`, `crook`, `hills`, `anchor`, `oillamp`,
  `cairn`, `dove`, `rainbow` — each equal to its entry in `packages/server/data/line-art.json` (already on `main`).
- `DesignCatalogue.builtIn.coverDesigns` lists the ten new covers after today's 24, in this order — `lighthouse`,
  `cairn`, `shepherd`, `livingwater`, `covenant`, `dove`, `lamp`, `harvest`, `cup`, `anchor` — with exactly the values
  in "The ten new covers" below, so the built-in list equals the served file's (the existing test
  `DesignCatalogueTests.testBuiltInMatchesTheServedFileAndEveryEntryIsDrawable` compares their ids).

## Behaviour

- A catalogue JSON without the three lesson lists **fails to decode** (D46): the cached file of an older build is then
  deleted and refetched by the app.
- Each `named` searches only its own kind's lesson list (D17).
- A cover whose design has `block` places its title block from it, in the proof's 393-wide cover units, scaled exactly as
  `CoverPage` scales its per-id table today; `block.top` is the same number that table holds as the block's top
  (`summit` 470 and `northstar` 440 reproduce from the proof); `align` is `left` or `center`; `right`, when present, is
  the block's right inset. A design without `block` uses the per-id table, as today (the 24 existing designs carry
  none). A cover with `block` never falls back to the *Middle* layout and never reads `anchor` for its title block.
- `lineArtMore` is drawn after `lineArt`, in order, with the same stroke rules. A cover naming a drawing the library
  lacks (in `lineArt` or `lineArtMore`) is not drawable.
- The ten new covers are drawable, so they are listed in every cover Theme sheet after the 24.
- Nothing a released build reads changes type, name or nullability.

## Renders asked for

One capture of C-173 `CoverPage` in `player` mode for each of the ten new covers, with eyebrow "DAY 1", title
"The Lord is my shepherd" and subtitle "Psalm 23", from the entries below.

## The decisions this implements (SPEC §Decisions, verbatim rows)

| # | Decision | Ruling | Who / date |
|---|---|---|---|
| D17 | Where themes are defined | `data/design-catalogue.json` gains `lessonThemes` (100), `lessonTextThemes` (100, ids `lt-<theme>`), `lessonBibleThemes` (100, ids `lt-<theme>`) and 10 `coverDesigns`, all written by `packages/server/scripts/lesson-themes/generate.mjs` from its own committed inputs `packages/server/scripts/lesson-themes/lesson-themes-proof.html` and `lesson-theme-tags.json` (copied from this folder by the generator task, byte-identical; this folder moves at ship and CI's path filters skip `docs/**`) — never by hand; a test regenerates and diffs. Lesson-only entries live under their own keys so released builds never list them. Why: one source for phone, web and server. Rejected: entries baked into the app (the web couldn't draw them); lesson-only entries mixed into `textThemes` (released builds would list 100 more themes). | (assumed at spec) 2026-12-17 |
| D21 | New covers in the cover sheet | The 10 line-art covers (cup, harvest, livingwater, lighthouse, shepherd, anchor, lamp, cairn, dove, covenant) are ordinary `coverDesigns` (family `lineArt`), listed in every cover Theme sheet after today's 24. Drawings, from the proof's own cover → art map (`lesson-themes-proof.html:928`): cup → chalice, harvest → wheat, livingwater → spring, lighthouse, shepherd → crook (plus hills, D33), anchor, lamp → oillamp, cairn, dove, covenant → rainbow — every one already in `data/line-art.json` (F3). Why: they are designs like *Vine*. Rejected: lesson-only covers — a leader couldn't pick them for one page, unlike every other cover. | (assumed at brainstorm) 2026-12-17 |
| D29 | d2m | Every file under `packages/iphone/MakeReadyUI/` is changed through d2m (`check_project_change` first: lane `fast` → edit only the files it lists and `report_project_change`; lane `handover` → `request_project_change` with the spec as a committed reference), never edited freely. The closed list: the new screen `new:lesson-theme-sheet` (frames 4953:13415, 4953:13634; flow 4940:12313) with accessibility identifiers `lesson-theme-<id>`, `lesson-theme-none`, `lesson-theme-select`, `lesson-theme-cancel` and one per chip; `LessonCard` (C-063) and `StudyProgramHomeScreen.State` gaining the theme label; `PollActivityView`, `WriteActivityView`, `PollZeroState` (C-162), `PollActivityScreen`, `WriteActivityScreen`, `YoutubeActivityScreen` and the `ActivitiesPlayerScreen` poll/write/YouTube slots drawing the stored ground and `style` (D43, D44); `DesignCatalogue.swift`, `TextTheme.named`, `BibleTheme.named` (`FlowThemeStyle.swift`) decoding and searching the lesson lists; `CoverPage.swift` reading `block` and `lineArtMore`; `LineArtLibrary` gaining the eleven drawings it lacks (D21 + hills). | (assumed at spec) 2026-12-17 · list closed by audit |
| D32 | Where a new cover's title sits | `coverDesigns[]` entries may carry `block: { top: number, align: "left"\|"center", right?: number }` in the proof's cover units; the generator emits it for the 10 new covers from `lesson-themes-proof.html:1035–1073`; web `CoverPage.tsx` and iPhone `CoverPage.swift` place the title block from `block` when present and from their per-id table otherwise (the 24 existing designs carry none). Why: position lives in code per id today, so a new id would fall to the *Middle* layout. Rejected: 10 more hard-coded rows in each renderer — two copies of proof numbers that must agree. | auto (recommended) 2026-12-17 |
| D33 | Shepherd's second drawing | `coverDesigns[]` entries may carry `lineArtMore: drawing[]`, drawn after `lineArt` in order; *shepherd* carries hills there. Both renderers draw it; the phone bundles `hills` too. Why: D8 — the approved cover has both. Rejected: dropping the hills (changes an approved look); making `lineArt` an array (a type change a released build would fail to decode). | auto (recommended) 2026-12-17 |
| D39 | A theme id nobody knows | `lessonThemes` ids, `lt-` ids and the 10 cover ids are append-only (a generator test fails when a committed id disappears). A client holding a `Lesson.theme` its catalogue lacks treats the lesson as unthemed: no label (D13), sheet opens on *None* (D5), no first card (D7), pages created as today (D6). `lessonTheme` on a document is validated by form only (`DESIGN_ID`), never against the catalogue. | auto (recommended) 2026-12-17 |
| D46 | The phone's cached catalogue | `DesignCatalogue` decodes `lessonThemes`, `lessonTextThemes` and `lessonBibleThemes` as **required**; a cache written by an older build (same etag, no lists) fails to decode, is deleted and refetched. An XCTest covers "cache in the old shape". Why: optional lists plus a 304 would leave the sheet empty for good. Rejected: renaming the cache file — leaves the old file on disk. | auto (recommended) 2026-12-17 |

## The contract row (frozen)

| Contract | Producer | Consumers | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| `GET /api/design-catalogue` | server | iphone, web | as today | — | adds `lessonThemes[]` — `{ id, name, group, look, for, tags{topic,season,use}, palette{base,ink,accent,font}, cover{design, stockId\|null, tone\|null}, text, bible, poll{ground}, write{ground}, youtube{ground} }`, `lessonTextThemes[]` and `lessonBibleThemes[]` (the existing text/Bible entry shapes), 10 more `coverDesigns` (family `lineArt`); any `coverDesigns` entry may carry `block{top, align, right?}` (D32) and `lineArtMore[]` (D33); new etag | 503 as today |

## One lesson theme and its two lesson-only entries, as served

```json
{
 "lessonThemes": [
  {
   "id": "evergreen",
   "name": "Evergreen",
   "group": "Church year",
   "look": "dark",
   "for": "Advent, steady faith, Psalm 1",
   "tags": {
    "topic": [
     "faithfulness",
     "hope",
     "growth"
    ],
    "season": [
     "advent",
     "winter"
    ],
    "use": [
     "bible study",
     "small group"
    ]
   },
   "palette": {
    "base": "#1F3B2F",
    "ink": "#F3EAD6",
    "accent": "#C9A96A",
    "font": "classic"
   },
   "cover": {
    "design": "evergreen",
    "stockId": "river",
    "tone": null
   },
   "text": "lt-evergreen",
   "bible": "lt-evergreen",
   "poll": {
    "ground": "#2D5A50"
   },
   "write": {
    "ground": "#1A2E25"
   },
   "youtube": {
    "ground": "#1F3B2F"
   }
  }
 ],
 "lessonTextThemes": [
  {
   "id": "lt-evergreen",
   "name": "Evergreen",
   "font": "serif",
   "weight": 700,
   "italic": false,
   "ink": "#FFFFFF",
   "accent": "#E8D9A8",
   "sizes": [
    38.06615776081425,
    24.631043256997454,
    19.033078880407125
   ],
   "alignments": [
    "center",
    "left",
    "left"
   ],
   "zone": {
    "x": 31.348600508905854,
    "y": 179.13486005089058,
    "width": 377.3027989821883,
    "height": 651.470737913486
   },
   "panelInset": 0,
   "background": {
    "kind": "tint",
    "wash": "#16402C",
    "stockId": "river"
   },
   "decorations": [
    {
     "kind": "cross"
    }
   ],
   "textCase": [
    "none",
    "none",
    "none"
   ],
   "lineHeight": [
    1.18,
    1.35,
    1.35
   ],
   "needsPhoto": true,
   "lineArt": {
    "artKey": "plaincross",
    "kind": "object",
    "w": 212,
    "h": 212,
    "strokes": [
     {
      "d": "M106,6 L106,206"
     },
     {
      "d": "M41,69 L171,69"
     }
    ],
    "color": "#E8D9A8",
    "tones": [],
    "x": 220,
    "y": 139.95,
    "width": 47.47,
    "rotation": 0
   }
  }
 ],
 "lessonBibleThemes": [
  {
   "id": "lt-evergreen",
   "name": "Evergreen",
   "family": "Solid",
   "font": "classic",
   "weight": 400,
   "italic": true,
   "ink": "#F3EAD6",
   "accent": "#C9A96A",
   "sizes": [
    32,
    21,
    17
   ],
   "alignments": [
    "center",
    "left",
    "left"
   ],
   "verse": "margin",
   "cite": "top",
   "citeFont": "sans",
   "citeSmallCaps": true,
   "dropCap": false,
   "padding": 28,
   "lineHeight": 1.35,
   "background": {
    "kind": "solid",
    "color": "#1F432C"
   },
   "decorations": [
    "frame"
   ],
   "badgeInk": null,
   "panel": null,
   "split": null,
   "band": null,
   "needsPhoto": false,
   "lineArt": null
  }
 ]
}
```

## The ten new covers, as served (`coverDesigns[24…33]`)

```json
[{"id":"lighthouse","family":"lineArt","solidColor":null,"wash":{"color":"#221442","opacity":0.84},"starterStockId":"beam","baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#F6D9A6","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"serif","weight":500,"italic":false,"size":42.54452926208651,"color":"#FFFFFF","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"sans","weight":500,"italic":false,"size":15.674300254452927,"color":"#E4D8F0","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"lighthouse","kind":"object","w":207,"h":212,"strokes":[{"d":"M83.1,187 L89.8,58.5 L116.6,58.5 L123.3,187"},{"d":"M87.5,103.2 L119,103.2"},{"d":"M85.4,142.3 L121,142.3"},{"d":"M84.2,58.5 L122.2,58.5"},{"d":"M93.2,28.3 L113.3,28.3 L113.3,58.5 L93.2,58.5 Z"},{"d":"M103.2,28.3 L103.2,58.5","opacity":0.5},{"d":"M89.8,28.3 L103.2,13.8 L116.6,28.3"},{"d":"M103.2,13.8 L103.2,6"},{"d":"M93.2,37.3 L6,11.6 M93.2,49.6 L6,76.4 M113.3,37.3 L201,11.6 M113.3,49.6 L201,76.4","opacity":0.4},{"d":"M59.6,188.1 Q103.2,179.2 146.8,188.1"},{"d":"M16.1,202.6 Q37.3,195.9 58.5,202.6 T101,202.6 T143.4,202.6 T185.9,202.6","opacity":0.55}],"color":"#F6D9A6","tones":[],"x":220.06,"y":419.87,"width":414.81,"rotation":0},"block":{"top":590,"align":"center"}},{"id":"cairn","family":"lineArt","solidColor":null,"wash":{"color":"#5C2616","opacity":0.82},"starterStockId":"redrock","baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#F3DDBF","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"display","weight":700,"italic":false,"size":40.30534351145038,"color":"#FFFFFF","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"mono","weight":400,"italic":false,"size":16.793893129770993,"color":"#F0D2BC","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"cairn","kind":"object","w":212,"h":149.5,"strokes":[{"d":"M160.9,126.2 A55.3,17.4 0 1 0 50.3,126.2 A55.3,17.4 0 1 0 160.9,126.2 Z"},{"d":"M143.5,90 A42.7,15.8 -4 1 0 58.3,96 A42.7,15.8 -4 1 0 143.5,90 Z"},{"d":"M141.8,65.8 A33.2,14.2 5 1 0 75.7,60 A33.2,14.2 5 1 0 141.8,65.8 Z"},{"d":"M127.6,34.4 A23.7,11.9 -6 1 0 80.5,39.3 A23.7,11.9 -6 1 0 127.6,34.4 Z"},{"d":"M121.4,15.5 A14.2,9.5 0 1 0 93,15.5 A14.2,9.5 0 1 0 121.4,15.5 Z"},{"d":"M6,143.5 L206,143.5","opacity":0.5}],"color":"#F3DDBF","tones":[],"x":220,"y":484.75,"width":300.27,"rotation":0},"block":{"top":566,"align":"center"}},{"id":"shepherd","family":"lineArt","solidColor":null,"wash":{"color":"#1E3028","opacity":0.82},"starterStockId":"meadow","baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#E9E2C8","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"serif","weight":500,"italic":false,"size":42.54452926208651,"color":"#FFFFFF","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"serif","weight":400,"italic":true,"size":16.793893129770993,"color":"#D6DEC9","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"crook","kind":"object","w":43.3,"h":212,"strokes":[{"d":"M37.3,206 L37.3,26.8 C37.3,-0.2 6,-0.2 6,22.6 C6,32.8 13.6,36.1 18.7,31.9"}],"color":"#E9E2C8","tones":[],"x":305.65,"y":545.44,"width":114.65,"rotation":0},"block":{"top":400,"align":"left","right":120},"lineArtMore":[{"artKey":"hills","kind":"edge","w":212,"h":27.3,"strokes":[{"d":"M6,21.3 Q67.1,2.9 118,11.1 T206,6","opacity":0.5}],"color":"#E9E2C8","tones":[],"x":220,"y":807.25,"width":466.42,"rotation":0}]},{"id":"livingwater","family":"lineArt","solidColor":null,"wash":{"color":"#08383A","opacity":0.84},"starterStockId":"falls","baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#BDEBDD","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"classic","weight":500,"italic":true,"size":44.783715012722645,"color":"#FFFFFF","uppercase":false,"anchor":"bottom","lineHeight":1.02},"subtitle":{"font":"sans","weight":500,"italic":false,"size":14.554707379134861,"color":"#D3EEE7","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"spring","kind":"object","w":212,"h":187.4,"strokes":[{"d":"M66.3,6 L145.7,6"},{"d":"M87,7.6 L87,148.9"},{"d":"M96.5,7.6 L96.5,148.9","opacity":0.6},{"d":"M106,7.6 L106,148.9"},{"d":"M115.5,7.6 L115.5,148.9","opacity":0.6},{"d":"M125,7.6 L125,148.9"},{"d":"M137.7,161.6 A31.7,6.3 0 1 0 74.3,161.6 A31.7,6.3 0 1 0 137.7,161.6 Z"},{"d":"M171.1,161.6 A65.1,12.7 0 1 0 40.9,161.6 A65.1,12.7 0 1 0 171.1,161.6 Z","opacity":0.6},{"d":"M206,161.6 A100,19.8 0 1 0 6,161.6 A100,19.8 0 1 0 206,161.6 Z","opacity":0.3}],"color":"#BDEBDD","tones":[],"x":219.38,"y":403.56,"width":299.04,"rotation":0},"block":{"top":520,"align":"center"}},{"id":"covenant","family":"lineArt","solidColor":null,"wash":{"color":"#282260","opacity":0.82},"starterStockId":"ridge","baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#F4DC9A","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"display","weight":700,"italic":false,"size":40.30534351145038,"color":"#FFFFFF","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"sans","weight":500,"italic":false,"size":15.674300254452927,"color":"#DCD8F2","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"rainbow","kind":"object","w":212,"h":99,"strokes":[{"d":"M18.8,93 A87,87 0 0 1 192.7,93"},{"d":"M30.3,93 A75.4,75.4 0 0 1 181.1,93","tone":2},{"d":"M41.9,93 A63.8,63.8 0 0 1 169.5,93","tone":3},{"d":"M6,93 L206,93","tone":2,"opacity":0.5}],"color":"#F2B8A0","tones":["#F4DC9A","#A9D6C8"],"x":220.06,"y":442.23,"width":409.44,"rotation":0},"block":{"top":520,"align":"center"}},{"id":"dove","family":"lineArt","solidColor":"#E6EDF3","wash":null,"starterStockId":null,"baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#3D5A80","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"classic","weight":500,"italic":false,"size":42.54452926208651,"color":"#22324A","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"sans","weight":500,"italic":false,"size":15.674300254452927,"color":"#4F6482","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"dove","kind":"object","w":169.7,"h":212,"strokes":[{"d":"M85.7,6 L85.7,69.8 M53.1,13.1 L71.5,72.7 M118.3,13.1 L99.9,72.7","opacity":0.3},{"d":"M24.7,177.6 L34.6,173.4 C38.9,164.9 50.2,162 58.8,167.7 C72.9,177.6 98.5,181.9 124,174.8 L159.5,159.2 L153.8,176.2 L163.7,184.7 L132.5,189 C107,201.7 67.3,203.2 46,190.4 C38.9,186.1 34.6,181.9 34.6,177.6"},{"d":"M68.7,176.2 C75.8,140.8 99.9,113.8 138.2,102.5 C128.3,125.1 122.6,150.7 105.6,179"},{"d":"M81.5,177.6 C81.5,153.5 91.4,135.1 107,125.1","opacity":0.5},{"d":"M47.4,172.7 A1.4,1.4 0 1 0 44.6,172.7 A1.4,1.4 0 1 0 47.4,172.7 Z","fill":true},{"d":"M27.6,177.6 C20.5,186.1 14.8,194.7 9.1,206"},{"d":"M26,188.6 A6.4,2.5 -30 1 0 14.9,195 A6.4,2.5 -30 1 0 26,188.6 Z"},{"d":"M14.6,196.7 A6.4,2.5 50 1 0 6.4,186.9 A6.4,2.5 50 1 0 14.6,196.7 Z"}],"color":"#3D5A80","tones":[],"x":218.15,"y":280.99,"width":267.92,"rotation":0},"block":{"top":480,"align":"center"}},{"id":"lamp","family":"lineArt","solidColor":"#1B1830","wash":null,"starterStockId":null,"baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#F2B65A","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"serif","weight":500,"italic":false,"size":44.783715012722645,"color":"#F5EEDF","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"serif","weight":400,"italic":true,"size":16.793893129770993,"color":"#D9CBB0","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"oillamp","kind":"object","w":212,"h":134.5,"strokes":[{"d":"M187.3,53.6 A28.8,28.8 0 1 0 129.6,53.6 A28.8,28.8 0 1 0 187.3,53.6 Z","opacity":0.25},{"d":"M206,53.6 A47.6,47.6 0 1 0 110.9,53.6 A47.6,47.6 0 1 0 206,53.6 Z","opacity":0.12},{"d":"M22.9,88.2 C25.8,111.2 51.8,118.4 77.7,118.4 C99.3,118.4 116.6,109.8 123.8,95.4 L155.5,76.6 L152.7,83.8 C144,93.9 129.6,98.3 116.6,102.6"},{"d":"M20.1,88.2 L125.3,88.2"},{"d":"M37.4,88.2 C43.1,69.4 96.5,69.4 106.5,88.2"},{"d":"M75.5,67.3 A3.6,3.6 0 1 0 68.3,67.3 A3.6,3.6 0 1 0 75.5,67.3 Z"},{"d":"M22.9,91 C1.3,86.7 -1.6,111.2 25.8,106.9"},{"d":"M61.9,118.4 L57.5,128.5 L99.3,128.5 L95,118.4"},{"d":"M157,73.7 C148.3,60.8 152.7,43.5 159.9,31.9 C167.1,46.4 170,60.8 157,73.7 Z"},{"d":"M157.7,69.4 C154.1,62.2 155.5,53.6 159.9,46.4 C163.5,55 164.2,62.2 157.7,69.4 Z","opacity":0.6}],"color":"#F2B65A","tones":[],"x":263.44,"y":415.4,"width":329.38,"rotation":0},"block":{"top":500,"align":"center"}},{"id":"harvest","family":"lineArt","solidColor":"#F1E6CC","wash":null,"starterStockId":null,"baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#9A6B2E","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"display","weight":700,"italic":false,"size":42.54452926208651,"color":"#3A2A14","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"serif","weight":400,"italic":true,"size":16.793893129770993,"color":"#6B5532","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"wheat","kind":"object","w":80.8,"h":212,"strokes":[{"d":"M42.3,206 L9.8,35.4"},{"d":"M24.4,91.8 A4.4,1.3 -74.8 1 0 22.2,100.2 A4.4,1.3 -74.8 1 0 24.4,91.8 Z"},{"d":"M16.9,93.2 A4.4,1.3 -126.8 1 0 22.2,100.2 A4.4,1.3 -126.8 1 0 16.9,93.2 Z"},{"d":"M22.7,82.4 A4.4,1.3 -74.8 1 0 20.4,90.8 A4.4,1.3 -74.8 1 0 22.7,82.4 Z"},{"d":"M15.2,83.8 A4.4,1.3 -126.8 1 0 20.4,90.8 A4.4,1.3 -126.8 1 0 15.2,83.8 Z"},{"d":"M20.9,73 A4.4,1.3 -74.8 1 0 18.6,81.4 A4.4,1.3 -74.8 1 0 20.9,73 Z"},{"d":"M13.4,74.5 A4.4,1.3 -126.8 1 0 18.6,81.4 A4.4,1.3 -126.8 1 0 13.4,74.5 Z"},{"d":"M19.1,63.6 A4.4,1.3 -74.8 1 0 16.8,72 A4.4,1.3 -74.8 1 0 19.1,63.6 Z"},{"d":"M11.6,65 A4.4,1.3 -126.8 1 0 16.8,72 A4.4,1.3 -126.8 1 0 11.6,65 Z"},{"d":"M17.3,54.3 A4.4,1.3 -74.8 1 0 15,62.7 A4.4,1.3 -74.8 1 0 17.3,54.3 Z"},{"d":"M9.8,55.7 A4.4,1.3 -126.8 1 0 15,62.7 A4.4,1.3 -126.8 1 0 9.8,55.7 Z"},{"d":"M15.5,44.8 A4.4,1.3 -74.8 1 0 13.2,53.3 A4.4,1.3 -74.8 1 0 15.5,44.8 Z"},{"d":"M8,46.3 A4.4,1.3 -126.8 1 0 13.2,53.3 A4.4,1.3 -126.8 1 0 8,46.3 Z"},{"d":"M13.7,35.5 A4.4,1.3 -74.8 1 0 11.4,43.9 A4.4,1.3 -74.8 1 0 13.7,35.5 Z"},{"d":"M6.2,36.9 A4.4,1.3 -126.8 1 0 11.4,43.9 A4.4,1.3 -126.8 1 0 6.2,36.9 Z"},{"d":"M9.8,35.4 L7.3,22.1","opacity":0.6},{"d":"M42.3,206 L40,19.5"},{"d":"M44.6,82.5 A4.4,1.3 -64.7 1 0 40.9,90.4 A4.4,1.3 -64.7 1 0 44.6,82.5 Z"},{"d":"M36.9,82.6 A4.4,1.3 -116.7 1 0 40.9,90.4 A4.4,1.3 -116.7 1 0 36.9,82.6 Z"},{"d":"M44.4,72.2 A4.4,1.3 -64.7 1 0 40.7,80.1 A4.4,1.3 -64.7 1 0 44.4,72.2 Z"},{"d":"M36.8,72.3 A4.4,1.3 -116.7 1 0 40.7,80.1 A4.4,1.3 -116.7 1 0 36.8,72.3 Z"},{"d":"M44.3,62 A4.4,1.3 -64.7 1 0 40.6,69.8 A4.4,1.3 -64.7 1 0 44.3,62 Z"},{"d":"M36.7,62.1 A4.4,1.3 -116.7 1 0 40.6,69.8 A4.4,1.3 -116.7 1 0 36.7,62.1 Z"},{"d":"M44.2,51.7 A4.4,1.3 -64.7 1 0 40.5,59.6 A4.4,1.3 -64.7 1 0 44.2,51.7 Z"},{"d":"M36.5,51.8 A4.4,1.3 -116.7 1 0 40.5,59.6 A4.4,1.3 -116.7 1 0 36.5,51.8 Z"},{"d":"M44.1,41.4 A4.4,1.3 -64.7 1 0 40.4,49.3 A4.4,1.3 -64.7 1 0 44.1,41.4 Z"},{"d":"M36.4,41.6 A4.4,1.3 -116.7 1 0 40.4,49.3 A4.4,1.3 -116.7 1 0 36.4,41.6 Z"},{"d":"M43.9,31.2 A4.4,1.3 -64.7 1 0 40.2,39.1 A4.4,1.3 -64.7 1 0 43.9,31.2 Z"},{"d":"M36.3,31.3 A4.4,1.3 -116.7 1 0 40.2,39.1 A4.4,1.3 -116.7 1 0 36.3,31.3 Z"},{"d":"M43.8,20.9 A4.4,1.3 -64.7 1 0 40.1,28.8 A4.4,1.3 -64.7 1 0 43.8,20.9 Z"},{"d":"M36.1,21 A4.4,1.3 -116.7 1 0 40.1,28.8 A4.4,1.3 -116.7 1 0 36.1,21 Z"},{"d":"M40,19.5 L39.8,6","opacity":0.6},{"d":"M42.3,206 L70.9,40.1"},{"d":"M65.2,96.1 A4.4,1.3 -54.2 1 0 60,103.1 A4.4,1.3 -54.2 1 0 65.2,96.1 Z"},{"d":"M57.6,94.8 A4.4,1.3 -106.2 1 0 60,103.1 A4.4,1.3 -106.2 1 0 57.6,94.8 Z"},{"d":"M66.7,87 A4.4,1.3 -54.2 1 0 61.6,94 A4.4,1.3 -54.2 1 0 66.7,87 Z"},{"d":"M59.2,85.6 A4.4,1.3 -106.2 1 0 61.6,94 A4.4,1.3 -106.2 1 0 59.2,85.6 Z"},{"d":"M68.3,77.8 A4.4,1.3 -54.2 1 0 63.2,84.9 A4.4,1.3 -54.2 1 0 68.3,77.8 Z"},{"d":"M60.7,76.5 A4.4,1.3 -106.2 1 0 63.2,84.9 A4.4,1.3 -106.2 1 0 60.7,76.5 Z"},{"d":"M69.9,68.7 A4.4,1.3 -54.2 1 0 64.8,75.8 A4.4,1.3 -54.2 1 0 69.9,68.7 Z"},{"d":"M62.3,67.4 A4.4,1.3 -106.2 1 0 64.8,75.8 A4.4,1.3 -106.2 1 0 62.3,67.4 Z"},{"d":"M71.4,59.6 A4.4,1.3 -54.2 1 0 66.3,66.7 A4.4,1.3 -54.2 1 0 71.4,59.6 Z"},{"d":"M63.9,58.3 A4.4,1.3 -106.2 1 0 66.3,66.7 A4.4,1.3 -106.2 1 0 63.9,58.3 Z"},{"d":"M73,50.4 A4.4,1.3 -54.2 1 0 67.9,57.5 A4.4,1.3 -54.2 1 0 73,50.4 Z"},{"d":"M65.5,49.2 A4.4,1.3 -106.2 1 0 67.9,57.5 A4.4,1.3 -106.2 1 0 65.5,49.2 Z"},{"d":"M74.6,41.4 A4.4,1.3 -54.2 1 0 69.5,48.4 A4.4,1.3 -54.2 1 0 74.6,41.4 Z"},{"d":"M67.1,40 A4.4,1.3 -106.2 1 0 69.5,48.4 A4.4,1.3 -106.2 1 0 67.1,40 Z"},{"d":"M70.9,40.1 L73.2,26.8","opacity":0.6}],"color":"#9A6B2E","tones":[],"x":274.47,"y":602.49,"width":228.06,"rotation":0},"block":{"top":130,"align":"left"}},{"id":"cup","family":"lineArt","solidColor":"#3A1220","wash":null,"starterStockId":null,"baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#E2B66E","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"classic","weight":500,"italic":true,"size":44.783715012722645,"color":"#F6E9D6","uppercase":false,"anchor":"bottom","lineHeight":1.02},"subtitle":{"font":"sans","weight":500,"italic":false,"size":15.674300254452927,"color":"#E3C9C3","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"chalice","kind":"object","w":118.7,"h":212,"strokes":[{"d":"M112.7,15.5 A53.3,9.5 0 1 0 6,15.5 A53.3,9.5 0 1 0 112.7,15.5 Z"},{"d":"M6,15.5 C6,84.1 32.7,114.6 59.3,114.6 C86,114.6 112.7,84.1 112.7,15.5"},{"d":"M59.3,114.6 L59.3,177.4"},{"d":"M67.9,147 A8.6,5.7 0 1 0 50.8,147 A8.6,5.7 0 1 0 67.9,147 Z"},{"d":"M25,206 C34.6,188.9 49.8,179.3 59.3,177.4 C68.9,179.3 84.1,188.9 93.6,206"},{"d":"M15.5,206 L103.1,206"},{"d":"M15.5,44.1 C25,72.7 38.4,89.8 53.6,99.3","opacity":0.4}],"color":"#E2B66E","tones":[],"x":219.44,"y":442.2,"width":139.5,"rotation":0},"block":{"top":550,"align":"center"}},{"id":"anchor","family":"lineArt","solidColor":"#0F2A3A","wash":null,"starterStockId":null,"baseColor":null,"eyebrow":{"font":"sans","weight":700,"italic":false,"size":13.435114503816793,"color":"#9FD8D0","uppercase":false,"anchor":"bottom","lineHeight":null},"title":{"font":"serif","weight":500,"italic":false,"size":42.54452926208651,"color":"#EAF6F3","uppercase":false,"anchor":"bottom","lineHeight":1.05},"subtitle":{"font":"sans","weight":500,"italic":false,"size":15.674300254452927,"color":"#BFDDD8","uppercase":false,"anchor":"bottom","lineHeight":null},"lineArt":{"artKey":"anchor","kind":"object","w":133.9,"h":212,"strokes":[{"d":"M77.5,16.6 A10.6,10.6 0 1 0 56.3,16.6 A10.6,10.6 0 1 0 77.5,16.6 Z"},{"d":"M66.9,27.2 L66.9,206"},{"d":"M36.5,52.4 L97.4,52.4"},{"d":"M36.5,52.4 A2.6,2.6 0 1 0 31.2,52.4 A2.6,2.6 0 1 0 36.5,52.4 Z"},{"d":"M102.7,52.4 A2.6,2.6 0 1 0 97.4,52.4 A2.6,2.6 0 1 0 102.7,52.4 Z"},{"d":"M15.3,159.6 C23.2,191.4 47.1,206 66.9,206 C86.8,206 110.6,191.4 118.6,159.6"},{"d":"M6,170.2 L15.3,159.6 L27.2,166.3"},{"d":"M127.9,170.2 L118.6,159.6 L106.7,166.3"},{"d":"M77.5,16.6 C102.7,25.9 110.6,59 93.4,85.5 C78.8,108 86.8,131.8 104,138.5","opacity":0.45}],"color":"#9FD8D0","tones":[],"x":219.38,"y":415.25,"width":226.27,"rotation":0},"block":{"top":580,"align":"center"}}]
```
