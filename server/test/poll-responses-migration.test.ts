/**
 * poll-activity SC1 (D3): the poll_responses table, its unique key and its summary/lock index.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import {
  createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

describe('poll_responses', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  it('poll_responses has its columns, unique key and index', async () => {
    const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'poll_responses'`
    expect(cols.map(c => c.column_name).sort()).toEqual(['activityKey', 'createdAt', 'id', 'memberId', 'optionId', 'scheduledLessonId'].sort())
    const idx = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'poll_responses'`
    expect(idx.some(i => /UNIQUE/.test(i.indexdef) && /"memberId".*"scheduledLessonId".*"activityKey".*"optionId"/.test(i.indexdef))).toBe(true)
    expect(idx.some(i => !/UNIQUE/.test(i.indexdef) && /"activityKey".*"scheduledLessonId"/.test(i.indexdef))).toBe(true)
  })

  it('a second identical pick is refused', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const row = { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: 'k1', optionId: 'o1' }
    await prisma.pollResponse.create({ data: row })
    await expect(prisma.pollResponse.create({ data: row })).rejects.toThrow()
  })
})
