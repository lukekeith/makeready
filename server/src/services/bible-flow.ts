/**
 * D18: the one conversion from a canvas Bible document to a flow one. Pure and deterministic; the iPhone
 * ports it and both are tested against `test/fixtures/bible-flow-conversion-cases.json`.
 */
import { scriptureReference } from './activity-document.js'

/** The y the Bible page places a locked scripture object at, by its vertical alignment (D18 rule 2). */
const LOCKED_KEY = { top: 143, center: 507, bottom: 871 } as const
const DEFAULT_PADDING = 32
const DROPPED = ['transform', 'animation', 'effect', 'label', 'listStyle', 'inset', 'verticalAlignment']
const TEXT_ONLY_DROPPED = ['reference', 'startNumber', 'verseNumbers']

const isLocked = (o: any): boolean => o.role === 'scripture' && scriptureReference.safeParse(o.reference).success
const lockedKey = (o: any): number => LOCKED_KEY[o.verticalAlignment as keyof typeof LOCKED_KEY] ?? LOCKED_KEY.top

function toBlock(o: any, locked: boolean): any {
  const drop = locked ? [...DROPPED, 'role'] : [...DROPPED, ...TEXT_ONLY_DROPPED]
  const block: any = Object.fromEntries(Object.entries(o).filter(([key]) => !drop.includes(key)))
  block.kind = locked ? 'scripture' : 'text'
  if (!locked) {
    if (block.role === 'scripture') block.role = 'body'
    block.size = Math.round(o.size * o.transform.scale * 100) / 100
  }
  return block
}

/** Gives a repeated id the lowest suffix (-2, -3…) not yet emitted. */
function uniqueIds(blocks: any[]): void {
  const emitted = new Set<string>()
  for (const block of blocks) {
    let id: string = block.id
    for (let n = 2; emitted.has(id); n++) id = `${block.id}-${n}`
    block.id = id
    emitted.add(id)
  }
}

/** Returns a new flow document for a canvas Bible one; any other document is returned as it came. */
export function canvasBibleToFlow(document: any): any {
  if (document?.kind !== 'bible' || document.content?.type !== 'canvas' || !Array.isArray(document.content.objects)) {
    return document
  }
  const { content, ...envelope } = structuredClone(document)
  const ordered = (content.objects as any[])
    .map((object, index) => ({ object, index, locked: isLocked(object) }))
    .filter(({ object }) => typeof object.text === 'string' && object.text.trim() !== '')
    .map((entry) => ({ ...entry, key: entry.locked ? lockedKey(entry.object) : entry.object.transform.y }))
    .sort((a, b) => a.key - b.key || a.object.transform.x - b.object.transform.x || a.index - b.index)

  const source = (ordered.find((e) => e.locked) ?? ordered.find((e) => e.object.role === 'scripture'))?.object
  const blocks = ordered.map(({ object, locked }) => toBlock(object, locked))
  uniqueIds(blocks)

  const { objects: _objects, verticalAnchor: _verticalAnchor, ...rest } = content
  return {
    ...envelope,
    content: {
      ...rest,
      type: 'flow',
      verticalAlignment: source?.verticalAlignment ?? 'top',
      padding: source?.inset ?? DEFAULT_PADDING,
      blocks,
      passages: content.passages ?? [],
    },
  }
}
