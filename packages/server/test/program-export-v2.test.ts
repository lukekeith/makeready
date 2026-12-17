/**
 * text-activity Task 10 (D43, D3, D34): the program export file is format version 2 on the new model.
 * Export writes each live lesson's draft, else its latest published version; import makes a new program
 * whose lessons each get a DRAFT with new activity keys, and refuses version 1.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import request from 'supertest'
import AdmZip from 'adm-zip'
import { app } from '../src/index.js'
import { prisma } from '../src/lib/prisma.js'
import { bearer } from './helpers/api-auth.js'
import { createContentWorld, createMedia, destroyContentWorld, seedPublishedLesson, type ContentWorld } from './helpers/content-world.js'

const doc = (body: string, extra: Record<string, unknown> = {}) => ({
  schemaVersion: 1,
  kind: 'text',
  background: { color: '#0E4A4D' },
  content: { type: 'canvas', verticalAnchor: 'center', objects: [] },
  actions: [],
  chrome: { topAction: 'none' },
  fallback: { title: 'x', body },
  ...extra,
})

describe('program export file, version 2', () => {
  let w: ContentWorld
  const importedProgramIds: string[] = []
  beforeAll(async () => { w = await createContentWorld() })
  afterAll(async () => {
    const lessonIds = (await prisma.lesson.findMany({ where: { programId: { in: importedProgramIds } }, select: { id: true } })).map((l) => l.id)
    await prisma.contentActivity.deleteMany({ where: { lessonVersion: { lessonId: { in: lessonIds } } } })
    await prisma.lessonVersion.deleteMany({ where: { lessonId: { in: lessonIds } } })
    await prisma.lesson.deleteMany({ where: { id: { in: lessonIds } } })
    await prisma.studyProgram.deleteMany({ where: { id: { in: importedProgramIds } } })
    await destroyContentWorld(w)
  })

  const exportFile = async (programId = w.programId) => {
    const r = await request(app)
      .post(`/api/programs/${programId}/export`)
      .set('Authorization', bearer(w.leader.token))
      .buffer(true)
      .parse((res, cb) => {
        const chunks: Buffer[] = []
        res.on('data', (c: Buffer) => chunks.push(c))
        res.on('end', () => cb(null, Buffer.concat(chunks)))
      })
    expect(r.status).toBe(200)
    return JSON.parse(new AdmZip(r.body as Buffer).getEntry('manifest.json')!.getData().toString('utf8'))
  }
  const importFile = async (file: unknown, token = w.leader.token) => {
    const zip = new AdmZip()
    zip.addFile('manifest.json', Buffer.from(JSON.stringify(file)))
    const r = await request(app).post('/api/programs/import').set('Authorization', bearer(token)).attach('file', zip.toBuffer(), 'program.zip')
    if (r.body?.program?.id) importedProgramIds.push(r.body.program.id)
    return r
  }

  it('export round-trips as version 2 and version 1 is refused', async () => {
    await seedPublishedLesson(w, [{ activityKey: 'k1' }])
    const file = await exportFile()
    expect(file.version).toBe(2)
    const imported = await importFile(file)
    expect(imported.status).toBe(201)
    const v1 = await importFile({ ...file, version: 1 })
    expect(v1.status).toBe(400); expect(v1.body.code).toBe('VALIDATION')
    expect(v1.body.error).toBe('Unsupported export version')
  })

  it("a lesson's theme round-trips; an unknown one is dropped with a warning", async () => {
    const lesson = await prisma.lesson.findFirstOrThrow({ where: { programId: w.programId }, orderBy: { position: 'asc' } })
    await prisma.lesson.update({ where: { id: lesson.id }, data: { theme: 'evergreen' } })
    const file = await exportFile()
    expect(file.lessons[0].theme).toBe('evergreen')
    const imported = await importFile(file)
    expect(imported.status).toBe(201); expect(imported.body.warnings).toEqual([])
    const copy = await prisma.lesson.findFirstOrThrow({ where: { programId: imported.body.program.id }, orderBy: { position: 'asc' } })
    expect(copy.theme).toBe('evergreen')
    const odd = await importFile({ ...file, lessons: file.lessons.map((l: any, i: number) => (i === 0 ? { ...l, theme: 'from-the-future' } : l)) })
    expect(odd.status).toBe(201)
    expect(odd.body.warnings).toEqual([`Lesson ${file.lessons[0].position}: unknown theme "from-the-future" was removed`])
    expect((await prisma.lesson.findFirstOrThrow({ where: { programId: odd.body.program.id }, orderBy: { position: 'asc' } })).theme).toBeNull()
  })

  it('export writes the draft when one exists, else the latest published version', async () => {
    await seedPublishedLesson(w, [{ activityKey: 'p1' }])
    await prisma.contentActivity.create({
      data: { lessonVersionId: w.draftVersionId, activityKey: 'd1', position: 0, kind: 'text', title: 'Drafted', document: doc('from the draft') },
    })
    const file = await exportFile()
    const drafted = file.lessons.find((l: any) => l.activities.some((a: any) => a.title === 'Drafted'))
    expect(drafted.activities[0]).toEqual({ kind: 'text', title: 'Drafted', document: doc('from the draft') })
    const published = file.lessons.find((l: any) => l.title === 'Published day')
    expect(published.activities).toHaveLength(1)
  })

  it('import makes a new program with a draft per lesson and fresh activity keys', async () => {
    const file = await exportFile()
    const r = await importFile(file)
    expect(r.status).toBe(201)
    const programId = r.body.program.id as string
    expect(programId).not.toBe(w.programId)
    const lessons = await prisma.lesson.findMany({ where: { programId }, orderBy: { position: 'asc' }, include: { versions: { include: { activities: true } } } })
    expect(lessons.map((l) => l.position)).toEqual(file.lessons.map((_: unknown, i: number) => i + 1))
    for (const lesson of lessons) {
      expect(lesson.versions.map((v) => [v.status, v.number, v.enrollmentId])).toEqual([['DRAFT', 1, null]])
    }
    const keys = lessons.flatMap((l) => l.versions[0].activities.map((a) => a.activityKey))
    const oldKeys = (await prisma.contentActivity.findMany({ where: { lessonVersion: { lesson: { programId: w.programId } } }, select: { activityKey: true } })).map((a) => a.activityKey)
    expect(keys.length).toBeGreaterThan(0)
    expect(keys.filter((k) => oldKeys.includes(k))).toEqual([])
    expect((await prisma.studyProgram.findUniqueOrThrow({ where: { id: programId } })).isPublished).toBe(false)
  })

  it('import refuses a document that fails validation and a foreign media id, and creates nothing', async () => {
    const foreign = await createMedia(w.otherOrgId)
    const before = await prisma.studyProgram.count({ where: { creatorId: w.leader.userId } })
    const file = (document: unknown) => ({
      version: 2,
      program: { title: 'Bad import', description: null },
      lessons: [{ position: 1, title: 'L', activities: [{ kind: 'text', title: 'A', document }] }],
    })
    const malformed = await importFile(file(doc('x', { content: { type: 'nope' } })))
    const foreignImage = await importFile(file(doc('x', { background: { color: '#0E4A4D', image: { mediaId: foreign.id, focal: { x: 0.5, y: 0.5 } } } })))
    expect([malformed.status, malformed.body.code]).toEqual([400, 'VALIDATION'])
    expect([foreignImage.status, foreignImage.body.code]).toEqual([400, 'VALIDATION'])
    expect(await prisma.studyProgram.count({ where: { creatorId: w.leader.userId } })).toBe(before)
  })

  it('export of another organization\'s program is 404', async () => {
    const r = await request(app).post(`/api/programs/${w.programId}/export`).set('Authorization', bearer(w.outsider.token))
    expect(r.status).toBe(404)
  })

  it('export-preview counts flow blocks and the exported version by the 1.0 keys, and is 404 for another organization', async () => {
    const program = await prisma.studyProgram.create({
      data: { name: 'Preview program', days: 1, creatorId: w.leader.userId, organizationId: w.orgId },
    })
    const lesson = await prisma.lesson.create({ data: { programId: program.id, position: 1 } })
    const draft = await prisma.lessonVersion.create({ data: { lessonId: lesson.id, number: 1, status: 'DRAFT', title: 'Day 1' } })
    importedProgramIds.push(program.id)
    const make = (key: string, position: number, kind: string, document: Record<string, unknown>) =>
      prisma.contentActivity.create({ data: { lessonVersionId: draft.id, activityKey: key, position, kind, title: key, document: document as any } })
    await make('pv-text', 90, 'text', doc('t', { content: { type: 'canvas', verticalAnchor: 'center', objects: [{}, {}] } }))
    await make('pv-bible', 91, 'bible', {
      passages: [{ ref: 'a' }, { ref: 'b' }, { ref: 'c' }],
      content: { type: 'flow', blocks: [{ kind: 'text' }, { kind: 'scripture' }, { kind: 'spacer' }] },
    })
    await make('pv-video', 92, 'video', {})
    await make('pv-write', 93, 'write', {})

    const ok = await request(app).get(`/api/programs/${program.id}/export-preview`).set('Authorization', bearer(w.leader.token))
    expect(ok.status).toBe(200)
    expect(ok.body.preview.counts).toMatchObject({
      lessons: 1,
      activities: 4,
      activityTypes: { READ: 2, VIDEO: 1, USER_INPUT: 1 },
      videos: 1,
      scriptureReferences: 3,
      readBlocks: 4,
    })

    const other = await request(app).get(`/api/programs/${program.id}/export-preview`).set('Authorization', bearer(w.outsider.token))
    expect(other.status).toBe(404)
  })

  const coverDoc = {
    schemaVersion: 1, kind: 'cover', background: { color: '#1C1C1E' }, actions: [], chrome: { topAction: 'none' },
    fallback: { title: 'Day 1', body: 'Update the app to see this.' },
    content: { type: 'cover', theme: 'middle', eyebrow: { text: null }, title: {}, subtitle: { text: '' } },
  }

  it('import refuses a cover activity and creates nothing', async () => {
    const before = await prisma.studyProgram.count()
    const res = await importFile({
      version: 2,
      program: { title: 'Cover import', description: null },
      lessons: [{ position: 1, title: 'L', activities: [{ kind: 'cover', title: 'Cover sheet', document: coverDoc }] }],
    })
    expect(res.status).toBe(400)
    expect(res.body.code).toBe('VALIDATION')
    expect(res.body.error).toBe('lessons[position 1].activities[0]: kind "cover" can\'t be imported')
    expect(await prisma.studyProgram.count()).toBe(before)
  })

  it('export and its preview skip covers', async () => {
    const program = await prisma.studyProgram.create({
      data: { name: 'Cover export', days: 1, creatorId: w.leader.userId, organizationId: w.orgId },
    })
    importedProgramIds.push(program.id)
    const lesson = await prisma.lesson.create({ data: { programId: program.id, position: 1 } })
    const draft = await prisma.lessonVersion.create({ data: { lessonId: lesson.id, number: 1, status: 'DRAFT', title: 'Day 1' } })
    await prisma.contentActivity.createMany({ data: [
      { lessonVersionId: draft.id, activityKey: 'ex-cover', position: 0, kind: 'cover', title: 'Cover sheet', document: coverDoc },
      { lessonVersionId: draft.id, activityKey: 'ex-text', position: 1, kind: 'text', title: 'Page', document: doc('t') },
    ] })
    const file = await exportFile(program.id)
    expect(file.lessons[0].activities.map((a: { kind: string }) => a.kind)).toEqual(['text'])
    const preview = await request(app).get(`/api/programs/${program.id}/export-preview`).set('Authorization', bearer(w.leader.token))
    expect(preview.status).toBe(200)
    expect(preview.body.preview.counts.activities).toBe(1)
    expect(preview.body.preview.counts.activityTypes.READ).toBe(1)
  })
})
