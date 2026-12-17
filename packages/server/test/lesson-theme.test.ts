/**
 * lesson-theme-picker D14, D40: `Lesson.theme` is on the program read and on both lesson-version reads.
 */
import request from 'supertest'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

describe('Lesson.theme on the reads (D14, D40)', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  it("a lesson's theme is on the program read and on both version reads", async () => {
    const get = (path: string) => request(app).get(path).set('Authorization', bearer(w.leader.token))
    const lesson = (await get(`/api/programs/${w.programId}`)).body.program.lessons[0]
    expect([lesson.theme, (await get(`/api/lessons/${lesson.id}/draft`)).body.lessonTheme]).toEqual([null, null])
    await prisma.lesson.update({ where: { id: lesson.id }, data: { theme: 'evergreen' } })
    expect((await get(`/api/programs/${w.programId}`)).body.program.lessons[0].theme).toBe('evergreen')
    const draft = (await get(`/api/lessons/${lesson.id}/draft`)).body
    expect([draft.lessonTheme, (await get(`/api/lesson-versions/${draft.version.id}`)).body.lessonTheme]).toEqual(['evergreen', 'evergreen'])
  })
})
