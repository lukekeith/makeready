import type { ClientPreviewPayload } from '@makeready/document'
import { ACTIVITY_KINDS, previewPayloadClientSchema } from '@makeready/document'
import { makeAutoObservable, runInAction } from 'mobx'
import { postToHost } from '../host'

export type PreviewStatus =
  | 'loading' | 'ready' | 'expired' | 'failed'
  | 'signIn' | 'leadersOnly' | 'noAccess' | 'nothingToPreview'

/** What a preview page loads: a hand-off token (C3), or a lesson or scheduled lesson by session (C12, C13). */
export interface PreviewSource {
  kind: 'token' | 'lesson' | 'scheduledLesson'
  id: string
}

const previewUrl = ({ kind, id }: PreviewSource): string => {
  const encoded = encodeURIComponent(id)
  if (kind === 'lesson') return `/api/lessons/${encoded}/preview`
  if (kind === 'scheduledLesson') return `/api/scheduled-lessons/${encoded}/preview`
  return `/api/preview/${encoded}`
}

/** C5's body (`GET /api/design-catalogue`); the renderers read the entries they need. */
export interface DesignCatalogue {
  version: string
  textThemes: Record<string, any>[]
  bibleThemes: Record<string, any>[]
  coverDesigns: Record<string, any>[]
  /** D17: lesson-only lists; absent from an older server's catalogue. */
  lessonThemes?: Record<string, any>[]
  lessonTextThemes?: Record<string, any>[]
  lessonBibleThemes?: Record<string, any>[]
}

/** Loads the preview's two reads, C3 and C5. Every request is a GET: a preview never writes (§web). */
export class PreviewStore {
  status: PreviewStatus = 'loading'
  payload: ClientPreviewPayload | null = null
  catalogue: DesignCatalogue | null = null
  /** `?muted=1`: the app was launched with `-previewMuted YES` (D23, P14). */
  readonly muted: boolean
  /** `?signin=leaders-only`: Google refused an account that is no leader (D19). */
  readonly signinLeadersOnly: boolean
  private source: PreviewSource | null = null

  constructor(search: string = typeof window === 'undefined' ? '' : window.location.search) {
    const query = new URLSearchParams(search)
    this.muted = query.get('muted') === '1'
    this.signinLeadersOnly = query.get('signin') === 'leaders-only'
    makeAutoObservable(this)
  }

  async load(source: PreviewSource): Promise<void> {
    this.source = source
    this.status = 'loading'
    try {
      const [previewReply, catalogueReply] = await Promise.all([
        fetch(previewUrl(source)),
        fetch('/api/design-catalogue'),
      ])
      if (source.kind === 'token') {
        if (previewReply.status === 410) {
          runInAction(() => { this.status = 'expired' })
          postToHost({ type: 'expired' })
          return
        }
      } else if (!previewReply.ok) {
        return this.showSessionError(previewReply)
      }
      if (!previewReply.ok || !catalogueReply.ok) return this.fail()
      const payload = previewPayloadClientSchema.safeParse(await previewReply.json())
      const catalogue = (await catalogueReply.json()) as DesignCatalogue
      if (!payload.success || !Array.isArray(catalogue.textThemes)) return this.fail()
      runInAction(() => {
        // D37: an activity kind this build does not know draws nothing.
        const known: readonly string[] = ACTIVITY_KINDS
        this.payload = { ...payload.data, activities: payload.data.activities.filter((a) => known.includes(a.kind)) }
        this.catalogue = catalogue
        this.status = 'ready'
      })
    } catch {
      this.fail()
    }
  }

  /** Reloads the stored source, not a token (F12). */
  async retry(): Promise<void> {
    if (this.source) await this.load(this.source)
  }

  /** D13, Local only: signs in as Fixtures, then reloads. */
  async devSignIn(): Promise<void> {
    await fetch('/auth/dev-login', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email: 'fixtures@makeready.local' }),
      credentials: 'same-origin',
    })
    await this.retry()
  }

  /** D18, D19: a session source's refusal, read from the preview reply alone. */
  private async showSessionError(reply: Response) {
    const code = ((await reply.json().catch(() => ({}))) as { code?: string } | null)?.code
    let status: PreviewStatus = 'failed'
    if (reply.status === 401) status = this.signinLeadersOnly ? 'leadersOnly' : 'signIn'
    else if (reply.status === 403) status = 'leadersOnly'
    else if (reply.status === 404 && code === 'NOT_FOUND') status = 'noAccess'
    else if (reply.status === 404 && code === 'NO_VERSION') status = 'nothingToPreview'
    runInAction(() => { this.status = status })
    if (status === 'signIn' || status === 'leadersOnly') window.history.replaceState(null, '', window.location.pathname)
  }

  private fail() {
    runInAction(() => { this.status = 'failed' })
  }
}
