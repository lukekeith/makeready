/**
 * The cover activity a lesson starts with (lesson-covers-everywhere D1), and the cover design catalogue the
 * backfill chooses from (D6, D12). The iPhone owns the real definitions — `ActivityDocument.cover()` and
 * `CoverTheme.catalogue` / `CoverDesign.of` in `MakeReadyUI/CoverPage.swift`; the catalogue is
 * `data/design-catalogue.json` (D19) and `test/lesson-cover-document.test.ts` pins it.
 */
import { getDesignCatalogue } from './design-catalogue.service.js'
import { coverFallback } from './lesson-version.service.js'

/** The activity title of every cover the server inserts. */
export const COVER_ACTIVITY_TITLE = 'Cover sheet'

export type CoverFamily = 'fullPhoto' | 'photoShape' | 'colourised' | 'solid' | 'lineArt'

export interface CoverDesign {
  id: string
  family: CoverFamily
  solidColor: string | null
  wash: { color: string; opacity: number } | null
}

/**
 * `CoverTheme.catalogue`, in order, read from the design catalogue file on first use (D19) — never at import, so an
 * invalid file cannot stop the API. The design keeps the four fields the backfill reads; the file holds the rest.
 */
let designs: readonly CoverDesign[] | null = null
const loadDesigns = (): readonly CoverDesign[] =>
  (designs ??= Object.freeze(
    getDesignCatalogue().body.coverDesigns.map((d) =>
      Object.freeze({ id: d.id, family: d.family, solidColor: d.solidColor, wash: d.wash ? Object.freeze({ ...d.wash }) : null }),
    ),
  ))

export const COVER_DESIGNS: readonly CoverDesign[] = new Proxy([] as CoverDesign[], {
  get: (_target, key) => Reflect.get(loadDesigns(), key),
  has: (_target, key) => Reflect.has(loadDesigns(), key),
  ownKeys: () => Reflect.ownKeys(loadDesigns()),
  getOwnPropertyDescriptor: (_target, key) => Reflect.getOwnPropertyDescriptor(loadDesigns(), key),
})

export function coverDesign(id: string): CoverDesign | undefined {
  return COVER_DESIGNS.find((d) => d.id === id)
}

/** A design with no solid colour is drawn over a picture. */
export function designNeedsPhoto(id: string): boolean {
  const found = coverDesign(id)
  return !!found && found.solidColor === null
}

/** D1: the iPhone's new cover, with the server's fallback. A fresh object on every call. */
export function newCoverDocument(title: string | null | undefined) {
  const background: { color: string; image?: { mediaId: string; focal: { x: number; y: number } }; wash?: { color: string; opacity: number } } =
    { color: '#1C1C1E' }
  return {
    schemaVersion: 1,
    kind: 'cover',
    background,
    actions: [] as unknown[],
    chrome: { topAction: 'none' },
    fallback: coverFallback(title),
    content: {
      type: 'cover',
      theme: 'middle',
      eyebrow: { visible: true, format: 'day' },
      title: {},
      subtitle: { text: '', visible: true },
    },
  }
}

/** D6: the new cover with a design applied the way `CoverEditModel.applyDesign` applies it. */
export function coverDocumentForDesign(input: { designId: string; mediaId: string | null; title: string | null }) {
  const chosen = coverDesign(input.designId)
  if (!chosen) throw new Error(`unknown cover design ${input.designId}`)
  const doc = newCoverDocument(input.title)
  doc.content.theme = chosen.id
  if (chosen.solidColor) {
    doc.background = { color: chosen.solidColor }
    return doc
  }
  if (input.mediaId) doc.background.image = { mediaId: input.mediaId, focal: { x: 0.5, y: 0.5 } }
  if (chosen.wash) doc.background.wash = { color: chosen.wash.color, opacity: chosen.wash.opacity }
  return doc
}
