/**
 * `npm run media:backgrounds:import -- --dir <folder> --api <server url>` (theme-backgrounds D5) — loads
 * every .jpg/.jpeg/.png/.webp directly in <folder> as a Background through the super-admin API, in
 * file-name order. Idempotent: a key already imported answers 409 and is skipped (D19). The server
 * resizes (D6) and enriches (D7); nothing is resized here.
 *
 *   MAKEREADY_API_KEY=mr_… npm run media:backgrounds:import -- --dir ~/Backgrounds --api https://api.makeready.org
 */
import { readdirSync, readFileSync, statSync } from 'node:fs'
import path from 'node:path'
import { pathToFileURL } from 'node:url'
import { arg, postMedia } from './lib/makeready-api.js'

const IMAGE = /\.(jpe?g|png|webp)$/i
const MAX_BYTES = 7 * 1024 * 1024 // the JSON body limit is 10 MB; base64 adds a third
const USAGE = 'usage: MAKEREADY_API_KEY=… npm run media:backgrounds:import -- --dir <folder> --api <server url>'

export interface BackgroundFile { file: string; key: string; title: string }
export interface ImportTally { added: number; skipped: number; failed: number }

/** The images directly in `dir` (no subfolders), by file name, with the key and title each derives. */
export function backgroundsFromDir(dir: string): BackgroundFile[] {
  return readdirSync(dir, { withFileTypes: true })
    .filter((e) => e.isFile() && IMAGE.test(e.name))
    .map((e) => e.name)
    .sort()
    .map((file) => {
      const stem = file.replace(IMAGE, '')
      const title = stem.replace(/^\d+-/, '').split('-').filter(Boolean)
        .map((w) => w.charAt(0).toUpperCase() + w.slice(1)).join(' ')
      return { file, key: stem.toLowerCase(), title }
    })
}

type Post = (api: string, key: string, body: unknown) => Promise<number>

/** Posts every image in `dir`, printing one line per file; returns the tally. */
export async function importFolder(opts: { dir: string; api: string; key: string; post?: Post }): Promise<ImportTally> {
  const post = opts.post ?? postMedia
  const tally: ImportTally = { added: 0, skipped: 0, failed: 0 }
  const fail = (file: string, reason: string) => { tally.failed++; console.error(`✗ ${file}: ${reason}`) }
  for (const { file, key, title } of backgroundsFromDir(opts.dir)) {
    if (!/^[a-z0-9-]+$/.test(key)) { fail(file, 'bad name'); continue }
    const full = path.join(opts.dir, file)
    if (statSync(full).size > MAX_BYTES) { fail(file, 'too large'); continue }
    let status: number
    try {
      status = await post(opts.api, opts.key, {
        imageData: readFileSync(full).toString('base64'), title, collection: 'backgrounds', collectionKey: key,
      })
    } catch (error) { fail(file, (error as Error).message); continue } // a dropped connection fails this file, not the run
    if (status === 201) { tally.added++; console.log(`+ ${file}`) }
    else if (status === 409) { tally.skipped++; console.log(`= ${file} (already there)`) }
    else fail(file, `HTTP ${status}`)
  }
  return tally
}

async function main(): Promise<void> {
  const dir = arg('dir')
  const api = arg('api')?.replace(/\/$/, '')
  const key = process.env.MAKEREADY_API_KEY
  if (!dir || !api || !key) { console.error(USAGE); process.exit(2) }
  const total = backgroundsFromDir(dir).length
  const { added, skipped, failed } = await importFolder({ dir, api, key })
  console.log(`Backgrounds → ${api}: ${added} added · ${skipped} skipped · ${failed} failed (of ${total})`)
  if (failed) process.exit(1)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((error: unknown) => {
    console.error(`media:backgrounds:import failed — ${(error as Error).message}`)
    process.exit(1)
  })
}
