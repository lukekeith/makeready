/**
 * lesson-theme-picker D14, D40: `Lesson.theme` is on the program read and on both lesson-version reads.
 */
import request from 'supertest'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { getLessonTheme } from '../src/services/design-catalogue.service.js'
import { coverDocumentForLessonTheme, newCoverDocument } from '../src/services/lesson-cover-document.js'
import { hideBackground, seedMappedBackgrounds } from './helpers/stock-backgrounds.js'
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

  it('Add lesson: a theme, none, an unknown one and a missing photo', async () => {
    const post = (body: object) => request(app).post(`/api/programs/${w.programId}/lessons`).set('Authorization', bearer(w.leader.token)).send(body)
    const coverOf = async (lessonId: string) => (await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersion: { lessonId }, kind: 'cover' } })).document as any
    const backgrounds = await seedMappedBackgrounds()
    const themed = await post({ title: 'Psalm 1', theme: 'evergreen' })
    expect([themed.status, themed.body.lesson.theme]).toEqual([200, 'evergreen'])
    expect(await coverOf(themed.body.lesson.id)).toEqual(coverDocumentForLessonTheme({ theme: getLessonTheme('evergreen')!, mediaId: backgrounds.river.id, title: 'Psalm 1' }))
    for (const body of [{ title: 'Plain' }, { title: 'Plain', theme: null }]) {
      const res = await post(body)
      expect([res.body.lesson.theme, await coverOf(res.body.lesson.id)]).toEqual([null, newCoverDocument('Plain')])
    }
    const bad = await post({ theme: 'no-such-theme' })
    expect(bad.status).toBe(400); expect(bad.body).toMatchObject({ success: false, code: 'VALIDATION', error: 'Unknown lesson theme' })
    await hideBackground('river')
    try { expect((await coverOf((await post({ theme: 'evergreen' })).body.lesson.id)).background).toEqual({ color: '#1F3B2F' }) } finally { await seedMappedBackgrounds() }
  })
})
