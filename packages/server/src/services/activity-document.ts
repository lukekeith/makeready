/**
 * The activity document (activity-viewer 02-content-schema §2–§9): the schemas and the pure validation live in
 * `@makeready/document` (D46) and are re-exported here so importers don't change. This module keeps what needs
 * Node or the server: the env-gated convert-on-write, the content hash and the reading-time estimate.
 */
import { createHash } from 'node:crypto'
import {
  CONTENT_BY_KIND,
  describeIssue,
  parseActivityDocument as parseDocument,
  type ParseResult,
} from '@makeready/document'
import { READING_WPM } from '../lib/reading-wpm.js'
import { canvasBibleToFlow } from './bible-flow.js'

export {
  ACTIVITY_KINDS,
  MAX_DOCUMENT_BYTES,
  YOUTUBE_VIDEO_ID,
  DESIGN_ID,
  lineArtStrokeSchema,
  scriptureReference,
  documentMediaRefs,
} from '@makeready/document'
export type { ActivityKind, ParseResult } from '@makeready/document'

/** Validates a document for `kind`; returns the input object with unknown fields intact. */
export function parseActivityDocument(input: unknown, kind: string): ParseResult {
  const parsed = parseDocument(input, kind)
  return parsed.ok ? convertOnWrite(parsed.document) : parsed
}

/** D17: with `BIBLE_FLOW_CONVERT_ON_WRITE=true` (read per call) a valid canvas Bible page is stored as flow. */
function convertOnWrite(document: any): ParseResult {
  if (process.env.BIBLE_FLOW_CONVERT_ON_WRITE !== 'true' || document.kind !== 'bible' || document.content?.type !== 'canvas') {
    return { ok: true, document }
  }
  const converted = canvasBibleToFlow(document)
  const body = CONTENT_BY_KIND.bible.safeParse(converted.content)
  if (!body.success) {
    const issue = body.error.issues[0]
    return { ok: false, code: 'VALIDATION', error: describeIssue({ ...issue, path: ['content', ...issue.path] }) }
  }
  return { ok: true, document: converted }
}


/** The `content.passages` list of a bible document; empty when absent. */
export function documentPassages(doc: any): any[] {
  return Array.isArray(doc?.content?.passages) ? doc.content.passages : []
}

/** A flow page's text and scripture blocks in page order; spacers read as nothing. */
function flowTexts(doc: any): string[] {
  const blocks: any[] = Array.isArray(doc?.content?.blocks) ? doc.content.blocks : []
  return blocks
    .filter((b) => b?.kind === 'text' || b?.kind === 'scripture')
    .map((b) => b.text)
    .filter((t): t is string => typeof t === 'string')
}

/** Canvas objects in reading order (y ascending, ties by array index — 02 §3). */
function canvasTexts(doc: any): string[] {
  const objects: any[] = Array.isArray(doc?.content?.objects) ? doc.content.objects : []
  return objects
    .map((o, index) => ({ o, index }))
    .sort((a, b) => (a.o?.transform?.y ?? 0) - (b.o?.transform?.y ?? 0) || a.index - b.index)
    .map(({ o }) => o?.text)
    .filter((t): t is string => typeof t === 'string')
}

/** Canvas or flow text in reading order, or the prompt (and description) of a `write`/`poll` page, joined with newlines. */
export function documentText(doc: any): string {
  const prompt = doc?.content?.prompt?.text
  const isStr = (t: unknown): t is string => typeof t === 'string'
  let texts: string[]
  if (doc?.content?.type === 'poll') {
    const options: any[] = Array.isArray(doc.content.options) ? doc.content.options : []
    texts = [prompt, doc.content.description?.text, ...options.map((o) => o?.label)].filter(isStr)
  } else if (doc?.content?.type === 'write') {
    texts = [prompt, doc.content.description?.text].filter(isStr)
  } else if (doc?.content?.type === 'cover') {
    texts = [doc.content.eyebrow?.text, doc.content.subtitle?.text].filter(isStr).filter((t) => t !== '')
  } else if (doc?.content?.type === 'flow') {
    texts = flowTexts(doc)
  } else {
    texts = canvasTexts(doc)
  }
  return texts.join('\n')
}

export function stableStringify(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(',')}]`
  if (value && typeof value === 'object') {
    const entries = Object.entries(value as Record<string, unknown>)
      .filter(([, v]) => v !== undefined)
      .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
    return `{${entries.map(([k, v]) => `${JSON.stringify(k)}:${stableStringify(v)}`).join(',')}}`
  }
  return JSON.stringify(value) ?? 'null'
}

/** sha256 over the lesson title and its activities by position, keys sorted recursively (D20). */
export function hashLessonContent(input: {
  title: string
  activities: { activityKey: string; position: number; kind: string; title: string; document: unknown }[]
}): string {
  const activities = [...input.activities]
    .sort((a, b) => a.position - b.position)
    .map(({ activityKey, position, kind, title, document }) => ({ activityKey, position, kind, title, document }))
  return createHash('sha256').update(stableStringify({ title: input.title, activities })).digest('hex')
}

/** Reading seconds for canvas, flow and `write` pages; `null` for video/youtube (filled from media at save). */
export function estimateDocumentSeconds(doc: any): number | null {
  const type = doc?.content?.type
  if (type === 'cover') return 3
  if (type !== 'canvas' && type !== 'flow' && type !== 'write') return null
  const words = documentText(doc).split(/\s+/).filter(Boolean).length
  return Math.ceil((words / READING_WPM) * 60)
}
