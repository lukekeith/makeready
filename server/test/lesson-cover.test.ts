/**
 * lesson-cover D3/D12/D14/D18/D19: a lesson version holds at most one cover, always first; the server writes its
 * fallback from the lesson title; publish carries it and counts it in the content hash.
 */
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest'
import request from 'supertest'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, destroyContentWorld, seedPublishedLesson, type ContentWorld } from './helpers/content-world.js'
import { copyLessonActivities } from '../src/services/lesson-copy.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

const EXAMPLE_TEXT = {
  schemaVersion: 1,
  kind: 'text',
  background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [] },
  actions: [],
  chrome: { topAction: 'none' },
  fallback: { title: 'x', body: 'y' },
}

const cover = (content: Record<string, unknown> = {}, extra: Record<string, unknown> = {}) => ({
  schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
  fallback: { title: 'Day 1', body: 'Update the app to see this.' },
  content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' }, ...content },
  ...extra,
})

type Actor = Pick<ContentWorld, 'leader'>
const auth = (a: Actor) => bearer(a.leader.token)
const post = (a: Actor, versionId: string, body: unknown) =>
  request(app).post(`/api/lesson-versions/${versionId}/activities`).set('Authorization', auth(a)).send(body as object)
const put = (a: Actor, id: string, body: unknown) =>
  request(app).put(`/api/content-activities/${id}`).set('Authorization', auth(a)).send(body as object)
const del = (a: Actor, id: string) => request(app).delete(`/api/content-activities/${id}`).set('Authorization', auth(a))
const order = (a: Actor, versionId: string, activityIds: string[]) =>
  request(app).patch(`/api/lesson-versions/${versionId}/activities/order`).set('Authorization', auth(a)).send({ activityIds })
const rows = (versionId: string) =>
  prisma.contentActivity.findMany({ where: { lessonVersionId: versionId }, orderBy: { position: 'asc' } })

describe('a cover is unique, first and owns its fallback', () => {
  let w: ContentWorld
  let v: string
  let v2: string
  beforeAll(async () => {
    w = await createContentWorld()
    v = w.draftVersionId
    const lesson2 = await prisma.lesson.create({ data: { programId: w.programId, position: 2 } })
    v2 = (await prisma.lessonVersion.create({ data: { lessonId: lesson2.id, number: 1, status: 'DRAFT', title: 'Day 2' } })).id
  })
  afterAll(async () => { await destroyContentWorld(w) })

  it('a cover is created at position 0 and the rest shift up; a second is 409', async () => {
    const t = (await post(w, v, { kind: 'text', title: 'Text', document: EXAMPLE_TEXT })).body.activity
    const c = await post(w, v, { kind: 'cover', title: 'Cover sheet', document: cover() })
    expect(c.status).toBe(201)
    expect(c.body.activity.position).toBe(0)
    expect((await rows(v)).map(r => [r.id, r.position])).toEqual([[c.body.activity.id, 0], [t.id, 1]])
    const again = await post(w, v, { kind: 'cover', title: 'Cover sheet', document: cover() })
    expect(again.status).toBe(409); expect(again.body.code).toBe('COVER_EXISTS')
  })
  it('a cover saved with top and a typed eyebrow is stored unchanged', async () => {
    const lesson3 = await prisma.lesson.create({ data: { programId: w.programId, position: 9 } })
    const v3 = (await prisma.lessonVersion.create({ data: { lessonId: lesson3.id, number: 1, status: 'DRAFT', title: 'Day 9' } })).id
    const res = await post(w, v3, { kind: 'cover', title: 'Cover', document: cover({ theme: 'top', eyebrow: { text: 'WEEK ONE' } }) })
    expect(res.status).toBe(201)
    const row = await prisma.contentActivity.findUniqueOrThrow({ where: { id: res.body.activity.id } })
    expect((row.document as any).content.theme).toBe('top')
    expect((row.document as any).content.eyebrow.text).toBe('WEEK ONE')
  })
  it('another kind is appended after the cover', async () => {
    const n = (await post(w, v, { kind: 'text', title: 'Later', document: EXAMPLE_TEXT })).body.activity
    expect(n.position).toBe((await rows(v)).length - 1)
    expect((await rows(v))[0].kind).toBe('cover')
  })
  it('the server writes the cover fallback from the lesson title', async () => {
    await prisma.lessonVersion.update({ where: { id: v }, data: { title: 'Grace' } })
    const id = (await rows(v))[0].id
    const p = await put(w, id, { document: cover({}, { fallback: { title: 'spoof', body: 'spoof' } }) })
    expect(p.status).toBe(200)
    expect(p.body.activity.document.fallback).toEqual({ title: 'Grace', body: 'Update the app to see this.' })
    await prisma.lessonVersion.update({ where: { id: v }, data: { title: null } })
    expect((await put(w, id, { document: cover() })).body.activity.document.fallback.title).toBe('Cover')
  })
  it('a reorder that does not start with the cover is 400 COVER_NOT_FIRST', async () => {
    const ids = (await rows(v)).map(r => r.id)
    const bad = await order(w, v, [...ids.slice(1), ids[0]])
    expect(bad.status).toBe(400); expect(bad.body.code).toBe('COVER_NOT_FIRST')
    expect((await order(w, v, [ids[0], ...ids.slice(1).reverse()])).status).toBe(200)
  })
  it('changing a cover\'s kind on replace is 400', async () => {
    const id = (await rows(v))[0].id
    expect((await put(w, id, { document: { ...EXAMPLE_TEXT } })).status).toBe(400)
  })
  it('deleting the cover closes the positions up', async () => {
    const id = (await rows(v))[0].id
    expect((await del(w, id)).status).toBe(200)
    expect((await rows(v)).map(r => r.position)).toEqual([...Array((await rows(v)).length).keys()])
    expect((await rows(v)).some(r => r.kind === 'cover')).toBe(false)
  })
  it('two concurrent cover creates make one cover', async () => {
    const [a, b] = await Promise.all([1, 2].map(() => post(w, v2, { kind: 'cover', title: 'Cover sheet', document: cover() })))
    expect([a.status, b.status].sort()).toEqual([201, 409])
  })
  it('publish carries the cover and the content hash changes with it', async () => {
    const s = await seedPublishedLesson(w, [{ activityKey: 'pub-text-1', text: 'Hello' }])
    const before = (await prisma.lessonVersion.findUnique({ where: { id: s.versionId } }))!.contentHash
    const draft = await request(app).get(`/api/lessons/${s.lessonId}/draft`).set('Authorization', auth(w))
    expect(draft.status).toBe(200)
    expect((await post(w, draft.body.version.id, { kind: 'cover', title: 'Cover sheet', document: cover() })).status).toBe(201)
    const pub = await request(app).post(`/api/programs/${w.programId}/publish`).set('Authorization', auth(w)).send({})
    expect(pub.status).toBe(200)
    const after = await prisma.lessonVersion.findFirst({
      where: { lessonId: s.lessonId, status: 'PUBLISHED' }, orderBy: { number: 'desc' }, include: { activities: { orderBy: { position: 'asc' } } },
    })
    expect(after!.contentHash).not.toBe(before)
    expect(after!.activities[0].kind).toBe('cover')
  })
})

describe('a cover follows its lesson and stays out of copies', () => {
  let w: ContentWorld
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => { await destroyContentWorld(w) })

  const lessonUrl = (lessonId: string) => `/api/programs/${w.programId}/lessons/${lessonId}`
  const coverRow = async (lessonId: string) => {
    const version = await prisma.lessonVersion.findFirstOrThrow({ where: { lessonId, enrollmentId: null, status: 'DRAFT' } })
    const row = await prisma.contentActivity.findFirstOrThrow({ where: { lessonVersionId: version.id, kind: 'cover' } })
    return { ...row, document: row.document as any }
  }

  it('a lesson rename refreshes the draft cover fallback title', async () => {
    expect((await post(w, w.draftVersionId, { kind: 'cover', title: 'Cover sheet', document: cover() })).status).toBe(201)
    await request(app).patch(lessonUrl(w.lessonId)).set('Authorization', bearer(w.leader.token)).send({ title: 'Renamed' })
    expect((await coverRow(w.lessonId)).document.fallback.title).toBe('Renamed')
    await request(app).patch(lessonUrl(w.lessonId)).set('Authorization', bearer(w.leader.token)).send({ title: null })
    expect((await coverRow(w.lessonId)).document.fallback.title).toBe('Cover')
  })

  it('copyLessonActivities skips a cover', async () => {
    const source = await prisma.lesson.create({ data: { programId: w.programId, position: 2 } })
    const sourceVersion = await prisma.lessonVersion.create({ data: { lessonId: source.id, number: 1, status: 'DRAFT', title: 'Src' } })
    const target = await prisma.lesson.create({ data: { programId: w.programId, position: 3 } })
    const targetVersion = await prisma.lessonVersion.create({ data: { lessonId: target.id, number: 1, status: 'DRAFT', title: 'Dst' } })
    await prisma.contentActivity.createMany({ data: [
      { lessonVersionId: sourceVersion.id, activityKey: 'copy-cover', position: 0, kind: 'cover', title: 'Cover sheet', document: cover() },
      { lessonVersionId: sourceVersion.id, activityKey: 'copy-text', position: 1, kind: 'text', title: 'Text', document: EXAMPLE_TEXT },
    ] })
    await prisma.contentActivity.create({ data: { lessonVersionId: targetVersion.id, activityKey: 'copy-existing', position: 0, kind: 'text', title: 'Existing', document: EXAMPLE_TEXT } })
    const n = await prisma.$transaction((tx) => copyLessonActivities(tx, source.id, targetVersion.id))
    expect(n).toBe(1)
    const copied = await rows(targetVersion.id)
    expect(copied.map((r) => r.kind)).not.toContain('cover')
    expect(copied.map((r) => r.position)).toEqual([0, 1])
  })
})
