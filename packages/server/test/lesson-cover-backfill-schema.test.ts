/**
 * lesson-covers-everywhere SC1, SC2: the run-once job marker and the backfill change log.
 */
import { randomUUID } from 'node:crypto'
import { describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'

describe('lesson cover backfill schema', () => {
  it('the backfill tables store a job marker and a change row', async () => {
    const name = `test-job-${randomUUID()}`
    const job = await prisma.dataJob.create({ data: { name } })
    expect(job.finishedAt).toBeNull()
    await prisma.dataJob.update({ where: { name }, data: { finishedAt: new Date(), summary: { programs: 0 } } })
    const change = await prisma.lessonCoverBackfillChange.create({ data: { lessonVersionId: randomUUID(), kind: 'title', previousTitle: 'Day 1', newTitle: 'Light' } })
    expect(change).toMatchObject({ activityId: null, previousTitle: 'Day 1', newTitle: 'Light' })
    await prisma.lessonCoverBackfillChange.delete({ where: { id: change.id } })
    await prisma.dataJob.delete({ where: { name } })
  })
})
