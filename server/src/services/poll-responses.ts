/**
 * poll-activity D1/D10/D14: how many answers a poll's `activityKey` holds, counted across every lesson
 * version, program draft and enrollment copy.
 */
import type { Prisma } from '../generated/prisma/index.js'

type Db = Prisma.TransactionClient

/** The poll keys among `rows`, ready for `pollResponseCounts` (no key is looked up twice). */
export function pollKeys(rows: { kind: string; activityKey: string }[]): string[] {
  return [...new Set(rows.filter((r) => r.kind === 'poll').map((r) => r.activityKey))]
}

/** Answer rows per activity key, one grouped query; a key with none counts 0. */
export async function pollResponseCounts(db: Db, activityKeys: string[]): Promise<Map<string, number>> {
  const counts = new Map<string, number>(activityKeys.map((k) => [k, 0]))
  if (activityKeys.length === 0) return counts
  const groups = await db.pollResponse.groupBy({ by: ['activityKey'], where: { activityKey: { in: activityKeys } }, _count: { _all: true } })
  for (const g of groups) counts.set(g.activityKey, g._count._all)
  return counts
}
