import type { PreviewPayload } from '@makeready/document'
import { previewPayloadSchema } from '@makeready/document'
import { makeAutoObservable, runInAction } from 'mobx'
import { postToHost } from '../host'

export type PreviewStatus = 'loading' | 'ready' | 'expired' | 'failed'

/** C5's body (`GET /api/design-catalogue`); the renderers read the entries they need. */
export interface DesignCatalogue {
  version: number
  textThemes: Record<string, any>[]
  bibleThemes: Record<string, any>[]
  coverDesigns: Record<string, any>[]
}

/** Loads the preview's two reads, C3 and C5. Every request is a GET: a preview never writes (§web). */
export class PreviewStore {
  status: PreviewStatus = 'loading'
  payload: PreviewPayload | null = null
  catalogue: DesignCatalogue | null = null
  /** `?muted=1`: the app was launched with `-previewMuted YES` (D23, P14). */
  readonly muted: boolean

  constructor(search: string = typeof window === 'undefined' ? '' : window.location.search) {
    this.muted = new URLSearchParams(search).get('muted') === '1'
    makeAutoObservable(this)
  }

  async load(token: string): Promise<void> {
    this.status = 'loading'
    try {
      const [previewReply, catalogueReply] = await Promise.all([
        fetch(`/api/preview/${encodeURIComponent(token)}`),
        fetch('/api/design-catalogue'),
      ])
      if (previewReply.status === 410) {
        runInAction(() => { this.status = 'expired' })
        postToHost({ type: 'expired' })
        return
      }
      if (!previewReply.ok || !catalogueReply.ok) return this.fail()
      const payload = previewPayloadSchema.safeParse(await previewReply.json())
      const catalogue = (await catalogueReply.json()) as DesignCatalogue
      if (!payload.success || !Array.isArray(catalogue.textThemes)) return this.fail()
      runInAction(() => {
        this.payload = payload.data
        this.catalogue = catalogue
        this.status = 'ready'
      })
    } catch {
      this.fail()
    }
  }

  private fail() {
    runInAction(() => { this.status = 'failed' })
  }
}
