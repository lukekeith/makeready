/**
 * write-activity D13/D14: a member's written response (replacing the previous one atomically) and the
 * per-enrollment read. A write is held by a scheduled lesson's own `currentVersion`, never a program's newest.
 */
import { prisma } from '../lib/prisma.js'
import { ContentError } from './content-errors.js'
import { enrollmentManageFilter } from './permission.js'

export type WriteReadActor = { userId: string } | { memberId: string }
export interface WriteNamedMember { id: string; name: string }
export interface LeaderWriteResponses {
  count: number
  responses: { member: WriteNamedMember; body: string; updatedAt: Date }[]
  notResponded: WriteNamedMember[]
}
export interface MemberWriteResponse { response: { body: string; updatedAt: Date } | null }

const notFound = () => new ContentError(404, 'NOT_FOUND', 'Not found')

/** A group member's display name: first + last trimmed, or the phone number when both are empty. */
function memberName(m: { id: string; firstName: string | null; lastName: string | null; phoneNumber: string }): WriteNamedMember {
  const name = [m.firstName, m.lastName].map((part) => part?.trim()).filter(Boolean).join(' ')
  return { id: m.id, name: name || m.phoneNumber }
}

/** Creates or replaces the member's response to one write on one scheduled lesson; latest wins (D13). */
export async function submitWriteResponse(
  memberId: string,
  activityKey: string,
  input: { scheduledLessonId: string; body: string },
): Promise<{ body: string; updatedAt: Date }> {
  const { scheduledLessonId, body } = input
  const scheduled = await prisma.scheduledLesson.findUnique({
    where: { id: scheduledLessonId },
    select: {
      enrollment: { select: { groupId: true } },
      currentVersion: { select: { activities: { where: { activityKey, kind: 'write' }, select: { id: true } } } },
    },
  })
  if (!scheduled) throw notFound()
  const membership = await prisma.groupMember.findUnique({
    where: { groupId_memberId: { groupId: scheduled.enrollment.groupId, memberId } },
    select: { isActive: true },
  })
  if (!membership?.isActive || scheduled.currentVersion.activities.length === 0) throw notFound()

  return prisma.$transaction(async (tx) => {
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtext(${memberId}::text || ${scheduledLessonId}::text || ${activityKey}::text))`
    const row = await tx.writeResponse.upsert({
      where: { memberId_scheduledLessonId_activityKey: { memberId, scheduledLessonId, activityKey } },
      create: { memberId, scheduledLessonId, activityKey, body },
      update: { body },
      select: { body: true, updatedAt: true },
    })
    return row
  })
}

/** The write's responses for one enrollment: all of them for a leader (D14), only their own for a member. */
export async function getWriteResponses(
  actor: WriteReadActor,
  activityKey: string,
  enrollmentId: string,
): Promise<LeaderWriteResponses | MemberWriteResponse> {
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

  const holder = await prisma.scheduledLesson.findFirst({
    where: { enrollmentId, currentVersion: { activities: { some: { activityKey, kind: 'write' } } } },
    select: { id: true },
  })
  if (!holder) throw notFound()

  if (!isLeader) {
    const own = await prisma.writeResponse.findFirst({
      where: { activityKey, memberId: actor.memberId, scheduledLesson: { enrollmentId } },
      orderBy: { updatedAt: 'desc' },
      select: { body: true, updatedAt: true },
    })
    return { response: own }
  }

  const rows = await prisma.writeResponse.findMany({
    where: { activityKey, scheduledLesson: { enrollmentId } },
    orderBy: { updatedAt: 'desc' },
    select: { body: true, updatedAt: true, member: { select: { id: true, firstName: true, lastName: true, phoneNumber: true } } },
  })
  const answered = new Set(rows.map((r) => r.member.id))
  const group = await prisma.groupMember.findMany({
    where: { groupId: enrollment.groupId, isActive: true, memberId: { not: null }, member: { id: { notIn: [...answered] } } },
    select: { member: { select: { id: true, firstName: true, lastName: true, phoneNumber: true } } },
  })
  return {
    count: answered.size,
    responses: rows.map((r) => ({ member: memberName(r.member), body: r.body, updatedAt: r.updatedAt })),
    notResponded: group.flatMap((g) => (g.member ? [memberName(g.member)] : [])),
  }
}
