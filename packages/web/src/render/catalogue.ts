import type { DesignCatalogue } from '../stores/PreviewStore'

/** The cover families this build can draw (D11); a design in any other family draws as `middle`. */
const DRAWN_FAMILIES = new Set(['fullPhoto', 'photoShape', 'colourised', 'solid', 'lineArt'])

export type CatalogueEntry = Record<string, any>
export type PageKind = 'text' | 'bible' | (string & {})

/**
 * D37: a text or Bible page's envelope `theme.id`, looked up among the themes of that page's kind.
 * An unknown or missing id, or a kind with no themes, is `null`: the page then draws its stored styles.
 */
export function lookupTheme(catalogue: DesignCatalogue, pageKind: PageKind, id: string | null | undefined): CatalogueEntry | null {
  if (!id) return null
  // D10, D17: `lt-` ids live in the lesson-only lists, and text and Bible share them, so the kinds never cross.
  const themes =
    pageKind === 'text' ? [...catalogue.textThemes, ...(catalogue.lessonTextThemes ?? [])]
    : pageKind === 'bible' ? [...catalogue.bibleThemes, ...(catalogue.lessonBibleThemes ?? [])]
    : []
  return themes.find((t) => t.id === id) ?? null
}

/** D37, D11: a cover's `content.theme` among `coverDesigns`; an unknown id, or a family this build cannot draw, is the `middle` design. */
export function lookupCover(catalogue: DesignCatalogue, id: string | null | undefined): CatalogueEntry {
  const drawable = (d: CatalogueEntry | undefined) => (d && DRAWN_FAMILIES.has(d.family) ? d : undefined)
  const found = drawable(catalogue.coverDesigns.find((d) => d.id === id))
  return found ?? drawable(catalogue.coverDesigns.find((d) => d.id === 'middle')) ?? catalogue.coverDesigns[0]
}
