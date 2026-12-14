/** lesson-covers-everywhere Task 3: the member studies payload counts no cover as an activity (D15). */
import { afterEach, beforeEach, describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import { listStudyEnrollments } from '../src/services/study-enrollment-view.js'
import { newCoverDocument } from '../src/services/lesson-cover-document.js'
import {
  createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

describe('study enrollment view', () => {
  let w: ContentWorld
  beforeEach(async () => { w = await createContentWorld() })
  afterEach(async () => {
    // A hard delete takes the world's program; destroyContentWorld expects it, so stand a stub in.
    await prisma.studyProgram.createMany({
      data: [{ id: w.programId, name: 'stub', days: 1, creatorId: w.leader.userId }], skipDuplicates: true,
    })
    await destroyContentWorld(w)
  })

  it('activityCount leaves the cover out', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const before = await prisma.contentActivity.count({ where: { lessonVersionId: s.versionIds[0] } })
    await prisma.contentActivity.create({ data: { lessonVersionId: s.versionIds[0], activityKey: `cover-${s.versionIds[0]}`, position: 50, kind: 'cover', title: 'Cover sheet', document: newCoverDocument(null) as any } })
    const [study] = await listStudyEnrollments(s.groupId, s.memberId)
    expect(study.lessons[0].activityCount).toBe(before)
  })
})
