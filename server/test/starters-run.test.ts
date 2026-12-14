/**
 * starters-from-backgrounds Task 4 (D4, D6, D10, D11): an unreferenced starter loses its stored files and its row,
 * a starter a document still names is kept and reported, `apply` repoints then deletes, and the CLI's flags.
 */
process.env.R2_PUBLIC_URL = 'https://images.test'

import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('../src/services/storage.js', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../src/services/storage.js')>()),
  deleteFromR2: vi.fn(async () => {}),
}))

import { prisma } from '../src/lib/prisma.js'
import { deleteFromR2 } from '../src/services/storage.js'
import { deleteStarters, runStartersFromBackgrounds } from '../src/services/starters-from-backgrounds.js'
import { parseStartersArgs } from '../src/scripts/starters-from-backgrounds.js'
import { createContentWorld, destroyContentWorld, type ContentWorld } from './helpers/content-world.js'
import { hideBackground, removeStarters, seedMappedBackgrounds, seedStarter } from './helpers/stock-backgrounds.js'

vi.setConfig({ testTimeout: 30_000, hookTimeout: 30_000 })

let w: ContentWorld
let scope: { programIds: string[]; templateIds: string[] }
let backupIds: string[] = []

const activity = async (key: string, document: unknown) => {
  const row = await prisma.contentActivity.create({
    data: { lessonVersionId: w.draftVersionId, activityKey: key, position: 1, kind: (document as any).kind, title: key, document: document as any },
  })
  backupIds.push(row.id)
  return row
}

beforeEach(async () => {
  vi.mocked(deleteFromR2).mockClear()
  w = await createContentWorld()
  await seedMappedBackgrounds(['ridge'])
  await hideBackground('lake')
  scope = { programIds: [w.programId], templateIds: [] }
})
afterEach(async () => {
  await prisma.activityDocumentBackup.deleteMany({ where: { sourceId: { in: backupIds } } })
  backupIds = []
  await removeStarters()
  await destroyContentWorld(w)
})

describe('starters-from-backgrounds run', () => {
  it('an unreferenced starter loses its files and its row', async () => {
    const ridge = await seedStarter('ridge')
    const river = await seedStarter('river')
    await prisma.media.update({ where: { id: river.id }, data: { url: 'https://made-up.example/river.jpeg' } })
    await prisma.mediaUsage.create({ data: { mediaId: ridge.id, usageType: 'PROGRAM_COVER', resourceId: w.programId } })
    expect(await deleteStarters()).toEqual({ deleted: ['ridge', 'river'], kept: [] })
    const six = ['', '-md', '-thumb'].flatMap((v) => ['jpeg', 'webp'].map((e) => `makeready/ridge-starter${v}.${e}`))
    expect(vi.mocked(deleteFromR2).mock.calls.map((c) => c[0]).sort()).toEqual(six.sort())
    expect(await prisma.media.count({ where: { id: { in: [ridge.id, river.id] } } })).toBe(0)
  })

  it('a starter a document still names is kept and reported', async () => {
    const lake = await seedStarter('lake')
    const row = await activity('lake-poster', { schemaVersion: 1, kind: 'video', background: { color: '#000000' }, content: { type: 'video', posterMediaId: lake.id } })
    const r = await runStartersFromBackgrounds({ mode: 'apply', ...scope })
    expect(r.kept).toEqual([{ stockId: 'lake', mediaId: lake.id, documents: [{ table: 'content_activities', id: row.id }] }])
    expect(r.missingKeys).toEqual(['11-moonwater'])
    expect(r.startersRemaining).toBe(1)
  })

  it('apply repoints then deletes', async () => {
    const ridge = await seedStarter('ridge')
    const image = { mediaId: ridge.id, focal: { x: 0.5, y: 0.5 } }
    const row = await activity('ridge-cover', { schemaVersion: 1, kind: 'cover', background: { color: '#000000', image }, content: { type: 'cover' } })
    expect(await runStartersFromBackgrounds({ mode: 'dry-run', ...scope })).toMatchObject({ deleted: [], startersRemaining: 1 })
    const kept = await runStartersFromBackgrounds({ mode: 'apply', keepStarters: true, ...scope })
    expect(kept.documents).toContainEqual({ table: 'content_activities', id: row.id, outcome: 'repointed' })
    expect(await runStartersFromBackgrounds({ mode: 'apply', ...scope })).toMatchObject({ deleted: ['ridge'], kept: [], startersRemaining: 0 })
  })

  it('the CLI flags', () => {
    expect(parseStartersArgs([])).toEqual({ mode: 'dry-run', keepStarters: false })
    expect(parseStartersArgs(['--apply', '--keep-starters'])).toEqual({ mode: 'apply', keepStarters: true })
    expect(() => parseStartersArgs(['--apply', '--restore'])).toThrow('Pass --apply or --restore, not both')
    expect(() => parseStartersArgs(['--keep-starters'])).toThrow('--keep-starters goes with --apply')
  })
})
