/**
 * lesson-covers-everywhere D1: every lesson the server creates through createLessonsFromTemplate starts with
 * a cover at position 0 — add lesson, a program from a template, and a program's days raised.
 */
import request from 'supertest'
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { newCoverDocument } from '../src/services/lesson-cover-document.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'

describe('new lessons start with a cover (D1)', () => {
  let w: ContentWorld
  let template: { id: string }
  const programIds: string[] = []
  beforeAll(async () => {
    w = await createContentWorld()
    template = await prisma.lessonTemplate.create({
      data: {
        name: 'Starter', isSystem: false, creatorId: w.leader.userId, organizationId: w.orgId,
        activities: {
          create: [{
            orderNumber: 1, title: 'Intro', kind: 'text',
            document: {
              schemaVersion: 1, kind: 'text', background: { color: '#0E4A4D' },
              content: { type: 'canvas', verticalAnchor: 'center', objects: [] }, actions: [], chrome: { topAction: 'none' },
              fallback: { title: 'Intro', body: 'Welcome' },
            },
          }],
        },
      },
    })
  })
  afterAll(async () => {
    await prisma.studyProgram.deleteMany({ where: { id: { in: programIds } } })
    await prisma.lessonTemplate.delete({ where: { id: template.id } })
    await destroyContentWorld(w)
  })

  it('POST lessons gives the new draft a cover first with the title as fallback', async () => {
    const res = await request(app).post(`/api/programs/${w.programId}/lessons`).set('Authorization', bearer(w.leader.token)).send({ title: 'Morning Light' })
    expect(res.status).toBe(200)
    const draft = await prisma.lessonVersion.findFirstOrThrow({ where: { lessonId: res.body.lesson.id, status: 'DRAFT' }, include: { activities: { orderBy: { position: 'asc' } } } })
    expect(draft.activities.map((a) => [a.position, a.kind, a.title, a.estimatedSeconds])).toEqual([[0, 'cover', 'Cover sheet', 3]])
    expect(draft.activities[0].document).toEqual(newCoverDocument('Morning Light'))
    expect(draft.estimatedSeconds).toBe(3)
    expect(res.body.lesson.activities[0].document.kind).toBe('cover')
  })

  it('a program from a template and raised days give each lesson a cover then the starters', async () => {
    const r = await request(app).post('/api/programs').set('Authorization', bearer(w.leader.token)).send({ name: 'T', templateId: template.id, days: 2 })
    programIds.push(r.body.program.id)
    const grown = await request(app).patch(`/api/programs/${r.body.program.id}`).set('Authorization', bearer(w.leader.token)).send({ days: 3 })
    expect(grown.status).toBe(200)
    const versions = await prisma.lessonVersion.findMany({ where: { lesson: { programId: r.body.program.id } }, include: { activities: { orderBy: { position: 'asc' } } } })
    expect(versions).toHaveLength(3)
    for (const v of versions) {
      expect(v.activities.map((a) => [a.position, a.kind])).toEqual([[0, 'cover'], [1, 'text']])
      expect((v.activities[0].document as any).fallback.title).toBe('Starter')
    }
    expect(new Set(versions.flatMap((v) => v.activities.map((a) => a.activityKey))).size).toBe(6)
  })
})
