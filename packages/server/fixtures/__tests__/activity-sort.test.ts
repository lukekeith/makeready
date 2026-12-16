import { describe, expect, it, vi } from 'vitest'
import { ACTIVITY_SORT_IDS, FIXTURE_ORG_ID, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { full } from '../screens/activity-sort.js'

function fakeCtx() {
  const prisma = {
    studyProgram: { create: vi.fn() },
    lesson: { create: vi.fn() },
    lessonVersion: { createMany: vi.fn() },
    contentActivity: { createMany: vi.fn() },
    media: { create: vi.fn() },
    video: { create: vi.fn() },
  }
  const ctx = { prisma, daysAgo: (n: number) => new Date(Date.UTC(2026, 11, 10 - n)) }
  return { prisma, ctx: ctx as unknown as Parameters<typeof full>[0] }
}

/** Runs `full` over the fake context and returns what it wrote. */
async function run() {
  const { prisma, ctx } = fakeCtx()
  await full(ctx)
  return {
    program: prisma.studyProgram.create.mock.calls[0][0].data,
    versions: prisma.lessonVersion.createMany.mock.calls.flatMap((c) => c[0].data) as Array<{ lessonId: string; status: string }>,
    rows: prisma.contentActivity.createMany.mock.calls.flatMap((c) => c[0].data) as Array<{
      id: string; activityKey: string; lessonVersionId: string; kind: string; position: number; title: string; document: unknown
    }>,
  }
}

describe('activity-sort fixture layer (activity-sort D17)', () => {
  it('uses program 217, clear of the other layers', () => {
    expect(ACTIVITY_SORT_IDS.programId).toBe(fixtureId('program', 217))
    expect(ACTIVITY_SORT_IDS.lessonIds).toEqual([fixtureId('lesson', 217_001), fixtureId('lesson', 217_002)])
  })

  it('creates one unpublished program led by the fixture user', async () => {
    const { program } = await run()
    expect(program).toMatchObject({
      id: ACTIVITY_SORT_IDS.programId, name: 'Sort Samples', days: 2, isPublished: false,
      creatorId: FIXTURE_USER_ID, leaderId: FIXTURE_USER_ID, organizationId: FIXTURE_ORG_ID,
    })
  })

  it('gives day 1 nine activities and day 2 one, as drafts', async () => {
    const { versions, rows } = await run()
    expect(versions.map((v) => [v.lessonId, v.status])).toEqual(ACTIVITY_SORT_IDS.lessonIds.map((id) => [id, 'DRAFT']))
    const [day1, day2] = ACTIVITY_SORT_IDS.draftVersionIds.map((id) => rows.filter((r) => r.lessonVersionId === id))
    expect(day1.map((r) => r.kind)).toEqual(['cover', 'text', 'text', 'bible', 'text', 'video', 'text', 'bible', 'text', 'text'])
    expect(day1.map((r) => r.position)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    expect(day2.map((r) => r.kind)).toEqual(['cover', 'text'])
  })

  it('gives every activity its own id, key, title and page', async () => {
    const { rows } = await run()
    const day1 = rows.slice(1, 10)
    for (const field of ['id', 'activityKey'] as const) expect(new Set(rows.map((r) => r[field])).size).toBe(12)
    expect(day1.map((r) => r.title)).toEqual(['Welcome', 'Opening prayer', 'John 3:16', 'Big idea', 'Watch', 'Think it over', 'John 1:3', 'Try this week', 'Closing prayer'])
    expect(new Set(day1.map((r) => JSON.stringify(r.document))).size).toBe(9)
  })
})
