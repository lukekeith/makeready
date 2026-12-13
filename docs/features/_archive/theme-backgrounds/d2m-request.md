# theme-backgrounds — d2m request

Two changes to d2m-built views, both for the Choose image page. Rulings: SPEC §Decisions D18, D23, D24.

## 1. PageHeader (C-040) — new tabs style (D18)

Add `PageHeader.Style.tabs`: a back glyph, then a horizontally scrolling row of C-069 `NavTabButton`s
(`hasAdd: false`). The selected tab is in its active treatment collapsed (expansion 0); the others are
inactive. The selected tab is scrolled into view; the row scrolls when the tabs do not fit.

Inputs:
- `tabs: [PageHeader.Tab]` (`id`, `label`)
- `selectedTabID: String`
- `onTabSelect: (String) -> Void`

Tabs the app passes: Photos · Media · Backgrounds. `titleMenu` stays for any other caller.
Note C-069 has no contract file of its own (it lives in `C-019-top-nav.md` §2b).
A cover pick's plain title ("Backgrounds" / "Choose image") uses today's `.default` style; no new style (D24).

## 2. media-home — collection presentation (D23)

`MediaHomeScreen` gains a presentation `.collection` (default `.dated`):
- the C-129 grid anchored at the top
- no month pills, no date label
- tiles in the order given
- Source, Leaders and Time chips hidden; search and Tags kept
- empty copy "No backgrounds yet"
- the existing failed state "Couldn't load photos · Retry"

The owner approves both renders before the container wires them.

## Landed

- C-040 `PageHeader.Style.tabs` with props `tabs: [PageHeader.Tab]` (`id`, `label`), `selectedTabID: String`, `onTabSelect: (String) -> Void`; previews `tabs` and `tabs-overflow` (d2m change cmxm2d8kb0005v0t5qwdhaugn).
- `MediaHomeScreen.State.presentation` `.dated` (default) | `.collection`; C-129 `MediaBrowser` `anchor: .top | .bottom` (default `.bottom`); previews `collection` and `collection-empty` (d2m change cmxm2m2r80012v0t5uq9y0z0r).
- Both landed on this branch at commit f90cc21b.
- Verified against the code: every name above matches the declarations in `PageHeader.swift`, `MediaHomeScreen.swift` and `MediaBrowser.swift`. The `tabs` and `tabs-overflow` previews are not `#Preview` blocks in `PageHeader.swift`; they are capture-fixture states (`ViewRegistry.swift` maps `props.style: "tabs"`). `collection` and `collection-empty` are `#Preview`s in `MediaHomeScreen.swift`.
