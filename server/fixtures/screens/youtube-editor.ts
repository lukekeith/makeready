/**
 * youtube-editor layer (youtube-activity Task 8, D21, D23): "YouTube Editor Samples" (program 216, unpublished) has one lesson whose
 * draft holds one empty YouTube activity to open. The walk pastes `https://youtu.be/GQI72THyO5I?t=90` into it and the
 * lookup resolves keyless through the cached `GQI72THyO5I` row that `screens/youtube-activity.ts` writes (the same
 * `full` scenario runs both layers). Reads only base ids, creates no org, user or group.
 */
import { youtubeDocument } from '../activity-documents.js'
import type { FixtureContext } from '../context.js'
import { FIXTURE_ORG_ID, FIXTURE_USER_ID, YOUTUBE_EDITOR_IDS as IDS, fixtureId } from '../ids.js'
import { writeVersions } from '../lesson-content.js'

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'YouTube Editor Samples',
      days: 1,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      isPublished: false,
      createdAt: ctx.daysAgo(4),
    },
  })
  await prisma.lesson.create({ data: { id: IDS.lessonId, programId: IDS.programId, position: 1 } })
  await writeVersions(
    ctx,
    [
      {
        id: IDS.draftVersionId,
        lessonId: IDS.lessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Day 1',
        estimatedSeconds: 300,
        activities: [
          { id: fixtureId('contentActivity', 2_160_001), activityKey: 'fixture-youtube-editor-empty', kind: 'youtube', title: 'YouTube', document: youtubeDocument('') },
        ],
      },
    ],
    ctx.daysAgo(1)
  )
}
