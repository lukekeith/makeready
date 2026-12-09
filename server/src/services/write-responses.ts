/**
 * write-activity D2/D7/D12: how many distinct members have written a response for a write's `activityKey`, counted
 * across every lesson version, program draft and enrollment copy, merged with the poll counts for one payload.
 */
import type { Prisma } from '../generated/prisma/index.js'
import { pollKeys, pollResponseCounts, versionScope } from './poll-responses.js'

type Db = Prisma.TransactionClient

/** The write keys among `rows`, ready for `writeResponseCounts` (no key is looked up twice). */
export function writeKeys(rows: { kind: string; activityKey: string }[]): string[] {
  return [...new Set(rows.filter((r) => r.kind === 'write').map((r) => r.activityKey))]
}

/** Distinct responding members per activity key (D12), one grouped query; a key with none counts 0. */
export async function writeResponseCounts(db: Db, activityKeys: string[], lessonVersionId?: string): Promise<Map<string, number>> {
  const counts = new Map<string, number>(activityKeys.map((k) => [k, 0]))
  if (activityKeys.length === 0) return counts
  const groups = await db.writeResponse.groupBy({ by: ['activityKey', 'memberId'], where: { activityKey: { in: activityKeys }, ...versionScope(lessonVersionId) } })
  for (const g of groups) counts.set(g.activityKey, (counts.get(g.activityKey) ?? 0) + 1)
  return counts
}

/** The poll and write response counts of `rows` as one Map key → count: at most one grouped query per kind (D12); `lessonVersionId` scopes both (D17). */
export async function activityResponseCounts(db: Db, rows: { kind: string; activityKey: string }[], lessonVersionId?: string): Promise<Map<string, number>> {
  const [polls, writes] = await Promise.all([
    pollResponseCounts(db, pollKeys(rows), lessonVersionId),
    writeResponseCounts(db, writeKeys(rows), lessonVersionId),
  ])
  return new Map([...polls, ...writes])
}
