/**
 * write-editor layer (write-activity Task 6, D17): the editor opens the same lesson as the write-activity screen — one
 * filled write, one empty write, one legacy-shaped write and one answered by 14 members (locked). `screens/write-activity.ts`
 * writes that world once; this layer adds nothing, so `full` keeps one copy and the editor's screen id is still an
 * implemented layer. Reads only base ids, creates no org, user or group.
 */
import type { FixtureContext } from '../context.js'

export async function full(_ctx: FixtureContext): Promise<void> {
  // Intentionally empty: see the header — the world lives in write-activity.ts (`ids.writeActivity`).
}
