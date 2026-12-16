import { observer } from 'mobx-react-lite'
import { useEffect, useState } from 'react'
import { HeightToggle } from './chrome/HeightToggle'
import { EndPage } from './viewer/EndPage'
import { CoverPage, type CoverDocument } from './render/CoverPage'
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

  if (store.status === 'ready' && store.payload) {
    const { payload } = store
    const width = stageWidth(viewport.width)
    const height = stageHeight({ viewportWidth: viewport.width, viewportHeight: viewport.height, mode })
    // The other renderers arrive with the text, Bible, video and poll tasks; until then each of their pages names its activity.
    const pages: PagerPage[] = [
      ...payload.activities.map((a) => ({
        key: a.activityKey,
        content:
          a.kind === 'cover' && store.catalogue ? (
            <CoverPage document={a.document as unknown as CoverDocument} lesson={payload.lesson} catalogue={store.catalogue} media={payload.media} width={width} height={height} />
          ) : (
            <div className="viewer-placeholder">{a.title ?? a.kind}</div>
          ),
      })),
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
