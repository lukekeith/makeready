/** theme-backgrounds D5/D19: the folder import derives keys and titles, posts each as a Background, skips a 409. */
import { afterAll, describe, expect, it, vi } from 'vitest'
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises'
import os from 'node:os'
import path from 'node:path'
import { backgroundsFromDir, importFolder } from '../scripts/media-backgrounds-import.js'

const made: string[] = []
afterAll(async () => { await Promise.all(made.map((d) => rm(d, { recursive: true, force: true }))) })

/** Writes files of the given byte sizes under a fresh temp folder. */
async function tempDir(files: Record<string, number>): Promise<string> {
  const dir = await mkdtemp(path.join(os.tmpdir(), 'backgrounds-import-'))
  made.push(dir)
  for (const [name, size] of Object.entries(files)) {
    await mkdir(path.dirname(path.join(dir, name)), { recursive: true })
    await writeFile(path.join(dir, name), Buffer.alloc(size, 1))
  }
  return dir
}

describe('media:backgrounds:import', () => {
  it('derives keys and titles in file-name order, ignoring subfolders and other files', async () => {
    const dir = await tempDir({ '02-Midnight-Rift.JPG': 1, '01-alpenglow.jpg': 1, 'notes.txt': 1, 'sub/03-x.jpg': 1, '10-fern.webp': 1 })
    expect(backgroundsFromDir(dir)).toEqual([
      { file: '01-alpenglow.jpg', key: '01-alpenglow', title: 'Alpenglow' },
      { file: '02-Midnight-Rift.JPG', key: '02-midnight-rift', title: 'Midnight Rift' },
      { file: '10-fern.webp', key: '10-fern', title: 'Fern' },
    ])
  })

  it('posts each as a Background, skips a 409, fails too large and a bad name', async () => {
    const dir = await tempDir({ '01-a.jpg': 1, '02-b.jpg': 1, '03-big.jpg': 7 * 1024 * 1024 + 1, '04 bad!.jpg': 1 })
    const post = vi.fn(async (_api: string, _key: string, body: any) => (body.collectionKey === '02-b' ? 409 : 201))
    expect(await importFolder({ dir, api: 'http://x', key: 'k', post })).toEqual({ added: 1, skipped: 1, failed: 2 })
    expect(post).toHaveBeenCalledTimes(2)
    expect(post.mock.calls[0][2]).toEqual({ imageData: expect.any(String), title: 'A', collection: 'backgrounds', collectionKey: '01-a' })
  })

  it('counts a post that throws as failed, keeps going and still returns the totals', async () => {
    const dir = await tempDir({ '01-a.jpg': 1, '02-b.jpg': 1, '03-c.jpg': 1 })
    const error = vi.spyOn(console, 'error').mockImplementation(() => {})
    const post = vi.fn(async (_api: string, _key: string, body: any) => {
      if (body.collectionKey === '02-b') throw new Error('ECONNRESET')
      return 201
    })
    expect(await importFolder({ dir, api: 'http://x', key: 'k', post })).toEqual({ added: 2, skipped: 0, failed: 1 })
    expect(post).toHaveBeenCalledTimes(3)
    expect(error).toHaveBeenCalledWith('✗ 02-b.jpg: ECONNRESET')
    error.mockRestore()
  })
})
