/**
 * The dressing step (fixtures-covers-and-themes D1-D8): every lesson version `writeVersions` writes gets a cover first
 * and a theme on each text canvas page and Bible flow page, unless it opts out. Pure - no database call, randomness or
 * clock - so a reset always writes the same lessons (D7, D15).
 */
import { COVER_ACTIVITY_TITLE, coverDocumentForDesign, designNeedsPhoto } from '../src/services/lesson-cover-document.js'
import { fixtureId } from './ids.js'
import type { ActivitySeed, VersionSeed } from './lesson-content.js'
import { applyBibleTheme, applyTextTheme, eligibleBibleThemes, eligibleTextThemes } from './themes.js'

const COVER_SUBTITLE_MAX = 160
const COVER_SECONDS = 3

/** 32-bit FNV-1a over the string's UTF-16 code units. */
export function stableHash(s: string): number {
  let h = 0x811c9dc5
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i)
    h = Math.imul(h, 0x01000193)
  }
  return h >>> 0
}

/** The integer in a fixture id's last twelve hex digits. */
export const fixtureNumber = (id: string): number => parseInt(id.slice(-12), 16)

/**
 * The covers fixtures pick from (D50): the 24 designs that predate the lesson themes, by an explicit list, so a cover
 * the catalogue gains later never changes which design a fixture lesson gets.
 */
export const FIXTURE_COVER_IDS: readonly string[] = [
  'middle', 'center', 'poster', 'viewfinder', 'whisper', 'band', 'split', 'arch', 'polaroid', 'porthole', 'tint', 'horizon',
  'halo', 'evergreen', 'frame', 'numeral', 'stack', 'notebook', 'summit', 'stillwaters', 'pathway', 'doorway', 'vine', 'northstar',
]

function coverFor(v: VersionSeed, backgrounds: readonly string[]): ActivitySeed {
  const h = stableHash(v.lessonId)
  const eligible = backgrounds.length > 0 ? FIXTURE_COVER_IDS : FIXTURE_COVER_IDS.filter((id) => !designNeedsPhoto(id))
  const designId = eligible[h % eligible.length]
  const mediaId = designNeedsPhoto(designId) ? backgrounds[h % backgrounds.length] : null
  const document = coverDocumentForDesign({ designId, mediaId, title: v.title })
  document.content.subtitle.text = (v.coverSubtitle ?? '').slice(0, COVER_SUBTITLE_MAX)
  return {
    id: fixtureId('contentActivity', 2 ** 47 + fixtureNumber(v.id)),
    activityKey: `fixture-cover-${fixtureNumber(v.lessonId)}`,
    kind: 'cover',
    title: COVER_ACTIVITY_TITLE,
    document,
    estimatedSeconds: COVER_SECONDS,
  }
}

function themed(a: ActivitySeed, backgrounds: readonly string[]): ActivitySeed {
  const doc = a.document as Record<string, any> | null
  if (a.unthemed || !doc || 'theme' in doc) return a
  const h = stableHash(a.activityKey)
  const pictures = backgrounds.length > 0
  if (a.kind === 'text' && doc.content?.type === 'canvas') {
    const pool = eligibleTextThemes(pictures)
    const theme = pool[h % pool.length]
    return { ...a, document: applyTextTheme(doc, theme, theme.needsPhoto ? backgrounds[h % backgrounds.length] : null) }
  }
  if (a.kind === 'bible' && doc.content?.type === 'flow') {
    const pool = eligibleBibleThemes(pictures)
    const theme = pool[h % pool.length]
    return { ...a, document: applyBibleTheme(doc, theme, theme.needsPhoto ? backgrounds[h % backgrounds.length] : null) }
  }
  return a
}

export function dressVersion(v: VersionSeed, backgrounds: readonly string[]): VersionSeed {
  if (v.bare) return v
  const pages = (v.activities ?? []).map((a) => themed(a, backgrounds))
  const activities = pages.some((a) => a.kind === 'cover') ? pages : [coverFor(v, backgrounds), ...pages]
  return { ...v, activities }
}
