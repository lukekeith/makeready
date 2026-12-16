/**
 * write-activity SC1 (D6): the write_responses table, its unique key and its summary/lock index.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { prisma } from '../src/lib/prisma.js'
import {
  createContentWorld, destroyContentWorld, seedEnrolledProgram, type ContentWorld,
} from './helpers/content-world.js'

describe('write_responses', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  it('write_responses has its columns, unique key and index', async () => {
    const cols = await prisma.$queryRaw<{ column_name: string }[]>`SELECT column_name FROM information_schema.columns WHERE table_name = 'write_responses'`
    expect(cols.map(c => c.column_name).sort()).toEqual(['activityKey', 'body', 'createdAt', 'id', 'memberId', 'scheduledLessonId', 'updatedAt'].sort())
    const idx = await prisma.$queryRaw<{ indexdef: string }[]>`SELECT indexdef FROM pg_indexes WHERE tablename = 'write_responses'`
    expect(idx.some(i => /UNIQUE/.test(i.indexdef) && /"memberId".*"scheduledLessonId".*"activityKey"/.test(i.indexdef))).toBe(true)
    expect(idx.some(i => !/UNIQUE/.test(i.indexdef) && /"activityKey".*"scheduledLessonId"/.test(i.indexdef))).toBe(true)
  })

  it('a second response for the same member, lesson and key is refused', async () => {
    const s = await seedEnrolledProgram(w, { lessons: 1 })
    const row = { memberId: s.memberId, scheduledLessonId: s.scheduledLessonIds[0], activityKey: 'k1', body: 'a' }
    await prisma.writeResponse.create({ data: row })
    await expect(prisma.writeResponse.create({ data: { ...row, body: 'b' } })).rejects.toThrow()
  })
})
