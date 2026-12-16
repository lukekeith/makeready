/**
 * poll-activity D1/D10/D14: how many distinct members have answered a poll's `activityKey`, counted across every lesson
 * version, program draft and enrollment copy.
 */
import type { Prisma } from '../generated/prisma/index.js'

type Db = Prisma.TransactionClient

/** The poll keys among `rows`, ready for `pollResponseCounts` (no key is looked up twice). */
export function pollKeys(rows: { kind: string; activityKey: string }[]): string[] {
  return [...new Set(rows.filter((r) => r.kind === 'poll').map((r) => r.activityKey))]
}

/** calendar-lesson-edit D17: only responses on scheduled lessons whose current version is `lessonVersionId`; no id matches all. */
export const versionScope = (lessonVersionId?: string) =>
  lessonVersionId ? { scheduledLesson: { currentVersionId: lessonVersionId } } : {}

/** Distinct answering members per activity key (D14), one grouped query; a key with none counts 0. */
export async function pollResponseCounts(db: Db, activityKeys: string[], lessonVersionId?: string): Promise<Map<string, number>> {
  const counts = new Map<string, number>(activityKeys.map((k) => [k, 0]))
  if (activityKeys.length === 0) return counts
  const groups = await db.pollResponse.groupBy({ by: ['activityKey', 'memberId'], where: { activityKey: { in: activityKeys }, ...versionScope(lessonVersionId) } })
  for (const g of groups) counts.set(g.activityKey, (counts.get(g.activityKey) ?? 0) + 1)
  return counts
}
