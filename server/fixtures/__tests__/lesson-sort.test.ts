import { describe, expect, it, vi } from 'vitest'
import { FIXTURE_ORG_ID, FIXTURE_USER_ID, LESSON_SORT_IDS, fixtureId } from '../ids.js'
import { full } from '../screens/lesson-sort.js'

function fakeCtx() {
  const prisma = {
    studyProgram: { create: vi.fn() },
    lesson: { create: vi.fn() },
    lessonVersion: { createMany: vi.fn() },
    contentActivity: { createMany: vi.fn() },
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
    versions: prisma.lessonVersion.createMany.mock.calls.flatMap((c) => c[0].data) as Array<{ lessonId: string; status: string; title: string }>,
    rows: prisma.contentActivity.createMany.mock.calls.flatMap((c) => c[0].data) as Array<{
      id: string; activityKey: string; lessonVersionId: string; kind: string; position: number; title: string; document: unknown
    }>,
  }
}

describe('lesson-sort fixture layer (lesson-sort D4, D14)', () => {
  it('creates one unpublished program, 218, led by the fixture user', async () => {
    const { program } = await run()
    expect(program).toMatchObject({
      id: fixtureId('program', 218), name: 'Lesson Sort Samples', days: 8, isPublished: false,
      creatorId: FIXTURE_USER_ID, leaderId: FIXTURE_USER_ID, organizationId: FIXTURE_ORG_ID,
    })
    expect(LESSON_SORT_IDS.lessonIds).toEqual([1, 2, 3, 4, 5, 6, 7, 8].map((n) => fixtureId('lesson', 218_000 + n)))
  })

  it('gives eight draft lessons, the sixth with no activities', async () => {
    const { versions, rows } = await run()
    expect(versions.map((v) => [v.lessonId, v.status])).toEqual(LESSON_SORT_IDS.lessonIds.map((id) => [id, 'DRAFT']))
    const kinds = LESSON_SORT_IDS.draftVersionIds.map((id) => rows.filter((r) => r.lessonVersionId === id).map((r) => r.kind))
    expect(kinds).toEqual([
      ['cover', 'text', 'bible'], ['cover', 'bible', 'text', 'poll'], ['cover', 'poll', 'text'], ['cover', 'text', 'write', 'bible', 'poll'],
      ['cover', 'write'], ['cover'], ['cover', 'bible', 'text', 'write'], ['cover', 'text', 'poll'],
    ])
  })

  it('tells every lesson and page apart', async () => {
    const { versions, rows: all } = await run()
    let rows = all
    expect(new Set(versions.map((v) => v.title)).size).toBe(8)
    expect(Math.max(...versions.map((v) => v.title.length))).toBeGreaterThan(40)
    expect(rows.filter((r) => r.kind === 'cover')).toHaveLength(8)
    rows = rows.filter((r) => r.kind !== 'cover')
    expect(rows.map((r) => r.id)).toEqual(Array.from({ length: 17 }, (_, i) => fixtureId('contentActivity', 2_180_001 + i)))
    for (const field of ['activityKey', 'title', 'document'] as const) {
      expect(new Set(rows.map((r) => JSON.stringify(r[field]))).size).toBe(17)
    }
  })
})
