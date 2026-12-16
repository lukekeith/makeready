/**
 * The cover activity a lesson starts with (lesson-covers-everywhere D1), and the cover design catalogue the
 * backfill chooses from (D6, D12). The iPhone owns the real definitions — `ActivityDocument.cover()` and
 * `CoverTheme.catalogue` / `CoverDesign.of` in `MakeReadyUI/CoverPage.swift`; the literals here mirror them and
 * `test/lesson-cover-document.test.ts` pins them.
 */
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

const design = (
  id: string, family: CoverFamily, solidColor: string | null = null, wash: { color: string; opacity: number } | null = null,
): CoverDesign => Object.freeze({ id, family, solidColor, wash: wash ? Object.freeze({ ...wash }) : null })

/** `CoverTheme.catalogue`, in order. */
export const COVER_DESIGNS: readonly CoverDesign[] = Object.freeze([
  design('middle', 'fullPhoto'), design('center', 'fullPhoto'), design('poster', 'fullPhoto'),
  design('viewfinder', 'fullPhoto'), design('whisper', 'fullPhoto'),
  design('band', 'photoShape'), design('split', 'photoShape'), design('arch', 'photoShape'),
  design('polaroid', 'photoShape'), design('porthole', 'photoShape'),
  design('tint', 'colourised', null, { color: '#34228C', opacity: 0.8 }),
  design('horizon', 'colourised', null, { color: '#0A4654', opacity: 0.8 }),
  design('halo', 'colourised', null, { color: '#5C162C', opacity: 0.82 }),
  design('evergreen', 'colourised', null, { color: '#16402C', opacity: 0.8 }),
  design('frame', 'solid', '#1F3B2F'), design('numeral', 'solid', '#221D4F'),
  design('stack', 'solid', '#E9B949'), design('notebook', 'solid', '#F4EFE3'),
  design('summit', 'lineArt', null, { color: '#1C2A4A', opacity: 0.82 }),
  design('stillwaters', 'lineArt', null, { color: '#0C424A', opacity: 0.82 }),
  design('pathway', 'lineArt', '#EFE4D0'),
  design('doorway', 'lineArt', null, { color: '#3A163E', opacity: 0.84 }),
  design('vine', 'lineArt', '#16302A'),
  design('northstar', 'lineArt', null, { color: '#0E122C', opacity: 0.86 }),
])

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
