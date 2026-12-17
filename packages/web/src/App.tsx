import { observer } from 'mobx-react-lite'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { HeightToggle } from './chrome/HeightToggle'
import { EndPage } from './viewer/EndPage'
import { BiblePage, type BibleDocument } from './render/BiblePage'
import { CoverPage, type CoverDocument } from './render/CoverPage'
import { TextPage, type TextDocument } from './render/TextPage'
import { PollPage, type PollDocument } from './render/PollPage'
import { WritePage, type WriteDocument } from './render/WritePage'
import { prefetchCaptions } from './render/captions'
import { VideoPage, type VideoDocument } from './render/VideoPage'
import { YouTubePage, type YouTubeDocument } from './render/YouTubePage'
import { Pager, type PagerPage } from './viewer/Pager'
import { keepWhileEditing, OPENING_MODE, stageHeight, stageWidth, type HeightMode } from './viewer/stage'
import { Route, Routes, useParams } from 'react-router-dom'
import { PreviewStore, type PreviewSource } from './stores/PreviewStore'
import { LeadersOnlyPage, NoAccessPage, NothingToPreviewPage, SignInPage } from './chrome/AccessPages'

/** A field is being edited, so a keyboard may be up. */
const editing = () => document.activeElement?.matches('textarea, input, [contenteditable]') ?? false

function useViewport() {
  const read = () => ({ width: window.innerWidth, height: window.innerHeight })
  const [size, setSize] = useState(read)
  useEffect(() => {
    const onResize = () => setSize((prev) => keepWhileEditing(prev, read(), editing()))
    window.addEventListener('resize', onResize)
    return () => window.removeEventListener('resize', onResize)
  }, [])
  return size
}

const PreviewPage = observer(function PreviewPage({ kind }: { kind: PreviewSource['kind'] }) {
  const { token, lessonId, scheduledLessonId } = useParams()
  const id = token ?? lessonId ?? scheduledLessonId ?? ''
  const [store] = useState(() => new PreviewStore())
  useEffect(() => { void store.load({ kind, id }) }, [store, kind, id])
  // D35: every video's captions are fetched once, when the preview opens.
  const [captions, setCaptions] = useState<Record<string, string>>({})
  useEffect(() => {
    if (!store.payload) return
    let current = true
    void prefetchCaptions(store.payload.media).then((urls) => { if (current) setCaptions(urls) })
    return () => { current = false }
  }, [store.payload])
  const viewport = useViewport()
  // A photo's stored dominant colour by its url: how the rail reads a photo behind it.
  const photoColour = useMemo(() => {
    const byUrl = new Map<string, string>()
    for (const m of Object.values(store.payload?.media ?? {})) if (m.dominantColor) byUrl.set(m.url, m.dominantColor)
    return (url: string) => byUrl.get(url)
  }, [store.payload])
  const [mode, setMode] = useState<HeightMode>(OPENING_MODE)
  // A text or Bible page that outgrows the stage reports how tall it is, so the pager can scroll it.
  const [pageHeights, setPageHeights] = useState<Record<string, number>>({})
  const reportHeight = useCallback((key: string, pixels: number) => {
    setPageHeights((prev) => (Math.abs((prev[key] ?? 0) - pixels) < 0.5 ? prev : { ...prev, [key]: pixels }))
  }, [])

  if (store.status === 'ready' && store.payload) {
    const { payload } = store
    const width = stageWidth(viewport.width)
    const height = stageHeight({ viewportWidth: viewport.width, viewportHeight: viewport.height, mode })
    const { catalogue } = store
    const pages: PagerPage[] = [
      ...payload.activities.map((a): PagerPage => {
        const key = a.activityKey
        const onPageHeight = (pixels: number) => reportHeight(key, pixels)
        if (catalogue && a.kind === 'cover') {
          return { key, content: <CoverPage document={a.document as unknown as CoverDocument} lesson={payload.lesson} catalogue={catalogue} media={payload.media} width={width} height={height} /> }
        }
        if (catalogue && a.kind === 'text') {
          return { key, height: pageHeights[key], content: <TextPage document={a.document as unknown as TextDocument} catalogue={catalogue} media={payload.media} width={width} height={height} onPageHeight={onPageHeight} /> }
        }
        if (catalogue && a.kind === 'bible') {
          return { key, height: pageHeights[key], content: <BiblePage document={a.document as unknown as BibleDocument} catalogue={catalogue} media={payload.media} width={width} height={height} onPageHeight={onPageHeight} /> }
        }
        if (a.kind === 'video') {
          return { key, content: <VideoPage document={a.document as unknown as VideoDocument} media={payload.media} captions={captions} muted={store.muted} /> }
        }
        if (a.kind === 'youtube') {
          return { key, content: <YouTubePage document={a.document as unknown as YouTubeDocument} youtube={a.youtube} muted={store.muted} /> }
        }
        if (a.kind === 'poll') return { key, content: <PollPage document={a.document as unknown as PollDocument} /> }
        if (a.kind === 'write') return { key, content: <WritePage document={a.document as unknown as WriteDocument} /> }
        return { key, content: <div className="viewer-placeholder">{a.title ?? a.kind}</div> }
      }),
      { key: 'end', content: <EndPage lessonTitle={payload.lesson.title ?? 'Preview'} /> },
    ]
    return (
      <main className="viewer-frame" data-status="ready" style={{ width }}>
        {payload.preview ? <HeightToggle mode={mode} onChange={setMode} /> : null}
        <Pager width={width} height={height} pages={pages} railPages={payload.activities.length} photoColour={photoColour} />
      </main>
    )
  }
  if (store.status === 'loading') {
    return <main className="chrome-stage" data-status="loading"><p className="chrome-message">Loading preview</p></main>
  }
  const path = window.location.pathname
  // D13: a rejected dev-login fetch is a dead button, not an unhandled rejection.
  const onDevSignIn = () => { store.devSignIn().catch(() => {}) }
  if (store.status === 'signIn') return <SignInPage path={path} dev={import.meta.env.DEV} onDevSignIn={onDevSignIn} />
  if (store.status === 'leadersOnly') return <LeadersOnlyPage path={path} dev={import.meta.env.DEV} onDevSignIn={onDevSignIn} />
  if (store.status === 'noAccess') return <NoAccessPage />
  if (store.status === 'nothingToPreview') return <NothingToPreviewPage />
  return (
    <main className="chrome-stage" data-status={store.status}>
      <p className="chrome-message">{store.status === 'expired' ? 'This preview has expired.' : 'This preview could not be loaded.'}</p>
      <button className="chrome-button" onClick={() => void store.retry()}>Retry</button>
    </main>
  )
})

export function App() {
  return (
    <Routes>
      <Route path="/preview/lessons/:lessonId" element={<PreviewPage kind="lesson" />} />
      <Route path="/preview/scheduled-lessons/:scheduledLessonId" element={<PreviewPage kind="scheduledLesson" />} />
      <Route path="/preview/:token" element={<PreviewPage kind="token" />} />
    </Routes>
  )
}
