/** Shared by the scripts that load MakeReady media through the super-admin API. */

/** The value after `--name` on the command line, or undefined. */
export function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`)
  return i >= 0 ? process.argv[i + 1] : undefined
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms))

/** POST /api/makeready/media; the HTTP status. A 429 retries up to 6 times at `retry-after` (default 1s) × attempt. */
export async function postMedia(api: string, key: string, body: unknown): Promise<number> {
  for (let attempt = 0; attempt < 6; attempt++) {
    const res = await fetch(`${api}/api/makeready/media`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}`, 'User-Agent': 'Mozilla/5.0 makeready-import' },
      body: JSON.stringify(body),
    })
    if (res.status !== 429) return res.status
    await sleep(Number(res.headers.get('retry-after') ?? 1) * 1000 * (attempt + 1))
  }
  return 429
}
