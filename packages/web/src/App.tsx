import { observer } from 'mobx-react-lite'
import { useCallback, useEffect, useState } from 'react'
import { HeightToggle } from './chrome/HeightToggle'
import { EndPage } from './viewer/EndPage'
import { BiblePage, type BibleDocument } from './render/BiblePage'
import { CoverPage, type CoverDocument } from './render/CoverPage'
import { TextPage, type TextDocument } from './render/TextPage'
import { Pager, type PagerPage } from './viewer/Pager'
import { stageHeight, stageWidth, type HeightMode } from './viewer/stage'
import { Route, Routes, useParams } from 'react-router-dom'
import { PreviewStore } from './stores/PreviewStore'

function useViewport() {
  const read = () => ({ width: window.innerWidth, height: window.innerHeight })
  const [size, setSize] = useState(read)
  useEffect(() => {
    const onResize = () => setSize(read())
    window.addEventListener('resize', onResize)
    return () => window.removeEventListener('resize', onResize)
  }, [])
  return size
}

const PreviewPage = observer(function PreviewPage() {
  const { token = '' } = useParams()
  const [store] = useState(() => new PreviewStore())
  useEffect(() => { void store.load(token) }, [store, token])
  const viewport = useViewport()
  const [mode, setMode] = useState<HeightMode>('browser')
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
    // The other renderers arrive with the video and poll tasks; until then each of their pages names its activity.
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
        return { key, content: <div className="viewer-placeholder">{a.title ?? a.kind}</div> }
      }),
      { key: 'end', content: <EndPage lessonTitle={payload.lesson.title ?? 'Preview'} /> },
    ]
    return (
      <main className="viewer-frame" data-status="ready" style={{ width }}>
        {payload.preview ? <HeightToggle mode={mode} onChange={setMode} /> : null}
        <Pager width={width} height={height} pages={pages} />
      </main>
    )
  }
  if (store.status === 'loading') {
    return <main className="chrome-stage" data-status="loading"><p className="chrome-message">Loading preview</p></main>
  }
  return (
    <main className="chrome-stage" data-status={store.status}>
      <p className="chrome-message">{store.status === 'expired' ? 'This preview has expired.' : 'This preview could not be loaded.'}</p>
      <button className="chrome-button" onClick={() => void store.load(token)}>Retry</button>
    </main>
  )
})

export function App() {
  return (
    <Routes>
      <Route path="/preview/:token" element={<PreviewPage />} />
    </Routes>
  )
}
