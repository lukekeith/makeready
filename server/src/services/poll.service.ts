/**
 * poll-activity D4/D11/D15/D17: a member's poll answer (replacing the previous one atomically) and the
 * per-enrollment summary. Options and labels always come from the poll document of a scheduled lesson's
 * own `currentVersion`, never from a program's newest version.
 */
import { prisma } from '../lib/prisma.js'
import { ContentError } from './content-errors.js'
import { enrollmentManageFilter } from './permission.js'

export type PollSummaryActor = { userId: string } | { memberId: string }
export interface PollNamedMember { id: string; name: string }
export interface PollSummary {
  count: number
  options: { id: string; label: string; count: number; members?: PollNamedMember[] }[]
  notAnswered?: PollNamedMember[]
}

interface PollContent { options: { id: string; label: string }[]; multiple?: boolean; showResults?: boolean }

const notFound = () => new ContentError(404, 'NOT_FOUND', 'Not found')

/** The `content` of a `poll` activity document, or null when the document is not a poll's. */
function pollContent(document: unknown): PollContent | null {
  const content = (document as { content?: { type?: string; options?: unknown } } | null)?.content
  if (content?.type !== 'poll' || !Array.isArray(content.options)) return null
  return content as PollContent
}

/** A group member's display name: first + last trimmed, or the phone number when both are empty. */
function memberName(m: { id: string; firstName: string | null; lastName: string | null; phoneNumber: string }): PollNamedMember {
  const name = [m.firstName, m.lastName].map((part) => part?.trim()).filter(Boolean).join(' ')
  return { id: m.id, name: name || m.phoneNumber }
}

/** Replaces the member's picks for one poll on one scheduled lesson; latest answer wins (D11, D15). */
export async function submitPollResponse(
  memberId: string,
  activityKey: string,
  input: { scheduledLessonId: string; optionIds: string[] },
): Promise<{ optionIds: string[] }> {
  const { scheduledLessonId, optionIds } = input
  const scheduled = await prisma.scheduledLesson.findUnique({
    where: { id: scheduledLessonId },
    select: {
      enrollment: { select: { groupId: true } },
      currentVersion: { select: { activities: { where: { activityKey, kind: 'poll' }, select: { document: true } } } },
    },
  })
  if (!scheduled) throw notFound()
  const membership = await prisma.groupMember.findUnique({
    where: { groupId_memberId: { groupId: scheduled.enrollment.groupId, memberId } },
    select: { isActive: true },
  })
  const poll = pollContent(scheduled.currentVersion.activities[0]?.document)
  if (!membership?.isActive || !poll) throw notFound()

  const known = new Set(poll.options.map((o) => o.id))
  if (optionIds.some((id) => !known.has(id))) throw new ContentError(400, 'VALIDATION', 'optionIds: unknown option')
  if (new Set(optionIds).size !== optionIds.length) throw new ContentError(400, 'VALIDATION', 'optionIds: repeated option')
  if (poll.multiple !== true && optionIds.length > 1) throw new ContentError(400, 'VALIDATION', 'optionIds: this poll takes one answer')

  await prisma.$transaction(async (tx) => {
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${memberId}::text || ${scheduledLessonId}::text || ${activityKey}::text))`
    await tx.pollResponse.deleteMany({ where: { memberId, scheduledLessonId, activityKey } })
    await tx.pollResponse.createMany({ data: optionIds.map((optionId) => ({ memberId, scheduledLessonId, activityKey, optionId })) })
  })
  return { optionIds }
}

/** The poll's answers for one enrollment: full for a leader (D4, D17), counts only for a member whose poll shows results. */
export async function getPollSummary(actor: PollSummaryActor, activityKey: string, enrollmentId: string): Promise<PollSummary> {
  const isLeader = 'userId' in actor
  const enrollment = await prisma.enrollment.findFirst({
    where: { id: enrollmentId, ...(isLeader ? await enrollmentManageFilter(actor.userId) : {}) },
    select: { groupId: true },
  })
  if (!enrollment) throw notFound()
  if (!isLeader) {
    const membership = await prisma.groupMember.findUnique({
      where: { groupId_memberId: { groupId: enrollment.groupId, memberId: actor.memberId } },
      select: { isActive: true },
    })
    if (!membership?.isActive) throw notFound()
  }

  const holders = await prisma.scheduledLesson.findMany({
    where: { enrollmentId, currentVersion: { activities: { some: { activityKey, kind: 'poll' } } } },
    select: { currentVersion: { select: { number: true, createdAt: true, activities: { where: { activityKey, kind: 'poll' }, select: { document: true } } } } },
  })
  const newest = holders
    .map((h) => h.currentVersion)
    .sort((a, b) => b.number - a.number || b.createdAt.getTime() - a.createdAt.getTime())[0]
  const poll = pollContent(newest?.activities[0]?.document)
  if (!poll) throw notFound()
  if (!isLeader && poll.showResults === false) throw new ContentError(403, 'FORBIDDEN', 'Results are hidden for this poll.')

  const rows = await prisma.pollResponse.findMany({
    where: { activityKey, scheduledLesson: { enrollmentId } },
    select: { optionId: true, member: { select: { id: true, firstName: true, lastName: true, phoneNumber: true } } },
  })
  const answered = new Set(rows.map((r) => r.member.id))
  const picksByOption = new Map<string, typeof rows>()
  for (const r of rows) picksByOption.set(r.optionId, [...(picksByOption.get(r.optionId) ?? []), r])
  const options = poll.options.map((o) => {
    const picks = picksByOption.get(o.id) ?? []
    return {
      id: o.id,
      label: o.label,
      count: picks.length,
      ...(isLeader ? { members: picks.map((r) => memberName(r.member)) } : {}),
    }
  })
  if (!isLeader) return { count: answered.size, options }

  const group = await prisma.groupMember.findMany({
    where: { groupId: enrollment.groupId, isActive: true, memberId: { not: null }, member: { id: { notIn: [...answered] } } },
    select: { member: { select: { id: true, firstName: true, lastName: true, phoneNumber: true } } },
  })
  return { count: answered.size, options, notAnswered: group.flatMap((g) => (g.member ? [memberName(g.member)] : [])) }
}
