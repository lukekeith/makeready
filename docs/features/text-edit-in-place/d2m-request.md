# text-edit-in-place — d2m request

Spec: `docs/features/text-edit-in-place/SPEC.md` (D1–D3, D5, D6, D12, D13, D15; findings F1–F4, F8). Owner-approved 2026-12-13.

## 1. activities-editor (§2 item 3, §13, §20, §33, §41.7, §59)

On a **text** page (`isPagedText`; block/Bible pages unchanged):

- The edited object and the highlighting object draw at their **stored transform** — centre, width, scale, rotation. Remove for text pages: the edit slot, the 150 ms transform↔slot animation (`editTransition`), `openTextLift`, and the sideways nudges `draftCentreX` / `slotCentreX`.
- With a text open or highlighting, the text page takes the bottom scroll inset (bars + keyboard) as block pages do, and `CanvasScrollDriver`'s `revealOffset` shows the object's **drawn bottom** (after scale and rotation) `typingClearance` above bar + keyboard; no scroll when already visible.
- Expose `static func revealOffset(objectBottom:viewport:containerHeight:keyboardOverlap:unit:topInset:) -> CGFloat?` (as `canvasMode` is) with contract tests: nil when visible; `objectBottom − (viewport − containerHeight − keyboardOverlap − typingClearance)` when behind.
- Width handles on the drawn frame: width × scale, and the object's rotation passed to C-091 (today `.zero`, `:4291`); `resizeDraft` / C-091 `clampedWidth` work in unscaled units. Grab areas and hit testing follow the drawn frame.
- Unchanged: other objects' dimming, the size slider, the Selection row. List markers, marks and highlights stay hidden while typing, as today (D15).
- New State input `placeholder: String?` (page-level, default nil), passed to every C-092 in editor mode.

## 2. C-092 CanvasTextObject

- Editor mode keeps the transform's scale and rotation (today `transformed`, `:431-437`, forces identity while editing).
- New prop `placeholder: String?` (default nil = "Type something…"), drawn in the object's own colour at the placeholder opacity (today always `Token.white50`, `:555`).

## 3. C-175 TextTheme

- New field `placeholder: String`, defaulted in the private init to "Are you walking with God, or just walking near Him?" (the design proof's short-tier demo line), so no catalogue entry is edited.
- Catalogue test: every theme carries it.

## Renders for the owner

1. A themed text page (Paper) with a rotated (about −6°), scaled (1.3) text open in place, keyboard up.
2. An empty themed page whose one empty box shows the grey demo line in the theme's ink, keyboard up.
3. A long text open in place, revealed above the keyboard.

## Known d2m state

C-092's build step was blocked on changed references; activities-editor has an open run stop (InlineActionRow / PinnedActionPill). Clear or work around as needed.
