/**
 * Reset's delete step (SPEC ui2-fixtures D7) — exactly, in this order:
 *  1. client_events of the fixture org or a fixture member (no FKs, so explicit);
 *  2. the fixture members, and poll-activity's 14 responders (cascades group_members, member_organizations, the
 *     lesson and activity progress and membership_events and poll_responses);
 *  3. groups, program_version_lessons (RESTRICT to lessons and versions), study_programs and lesson_templates whose organizationId is the fixture org (a
 *     backstop: organizationId has no FK; a template's creatorId is SetNull, so reset would
 *     otherwise leave it behind — master-search T6);
 *  4. the fixture YouTubeVideo rows by video ID (youtube-activity D21; no org column);
 *  5. the fixture users (FIXTURE_USER_IDS: the owner — cascading the owned
 *     org, and through creatorId its groups, programs, lessons, activities,
 *     enrollments, schedules, user_roles and member_organizations — and the
 *     Group-Leader user, cascading its user_role, and the Northside owner, cascading its org —
 *     media-library D20).
 * The system Owner role is never deleted. Nothing else is.
 */
import type { PrismaClient } from '../src/generated/prisma/index.js'
import { FIXTURE_LEADER_EMAIL, FIXTURE_YOUTUBE_VIDEO_IDS, FIXTURE_MEMBER_IDS, FIXTURE_ORG2_OWNER_EMAIL, FIXTURE_ORG_ID, FIXTURE_USER_EMAIL, FIXTURE_USER_IDS, POLL_MEMBER_IDS, WRITE_MEMBER_IDS } from './ids.js'

export type WipeClient = Pick<PrismaClient, 'clientEvent' | 'member' | 'group' | 'studyProgram' | 'programVersionLesson' | 'lessonTemplate' | 'youTubeVideo' | 'user'>

export const FIXTURE_CLIENT_EVENT_WHERE = {
  OR: [{ organizationId: FIXTURE_ORG_ID }, { memberId: { in: FIXTURE_MEMBER_IDS } }],
}

export async function wipeFixtures(prisma: WipeClient): Promise<void> {
  await prisma.clientEvent.deleteMany({ where: FIXTURE_CLIENT_EVENT_WHERE })
  await prisma.member.deleteMany({ where: { id: { in: [...FIXTURE_MEMBER_IDS, ...POLL_MEMBER_IDS, ...WRITE_MEMBER_IDS] } } })
  await prisma.group.deleteMany({ where: { organizationId: FIXTURE_ORG_ID } })
  // Frozen program-version rows hold their lessons and lesson versions with RESTRICT (text-activity), so they go first.
  await prisma.programVersionLesson.deleteMany({ where: { programVersion: { program: { organizationId: FIXTURE_ORG_ID } } } })
  await prisma.studyProgram.deleteMany({ where: { organizationId: FIXTURE_ORG_ID } })
  await prisma.lessonTemplate.deleteMany({ where: { organizationId: FIXTURE_ORG_ID } })
  // youtube-activity D21: cached rows have no org, so they go by their fixed video IDs.
  await prisma.youTubeVideo.deleteMany({ where: { videoId: { in: FIXTURE_YOUTUBE_VIDEO_IDS } } })
  await prisma.user.deleteMany({ where: { id: { in: FIXTURE_USER_IDS } } })
}

/** `fixtures:seed` refuses when this is true (D4). */
export async function fixtureUserExists(prisma: Pick<PrismaClient, 'user'>): Promise<boolean> {
  const user = await prisma.user.findFirst({
    where: { OR: [{ id: { in: FIXTURE_USER_IDS } }, { email: { in: [FIXTURE_USER_EMAIL, FIXTURE_LEADER_EMAIL, FIXTURE_ORG2_OWNER_EMAIL] } }] },
    select: { id: true },
  })
  return user !== null
}
