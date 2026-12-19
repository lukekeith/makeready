import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

/** The package root (`packages/web`), valid from both `server/` and `server-dist/`. */
export const webRoot = join(dirname(fileURLToPath(import.meta.url)), '..')
