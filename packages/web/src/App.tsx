import { observer } from 'mobx-react-lite'
import { useEffect, useState } from 'react'
import { Route, Routes, useParams } from 'react-router-dom'
import { PreviewStore } from './stores/PreviewStore'

const PreviewPage = observer(function PreviewPage() {
  const { token = '' } = useParams()
  const [store] = useState(() => new PreviewStore())
  useEffect(() => { void store.load(token) }, [store, token])

  if (store.status === 'ready' && store.payload) {
    return (
      <main className="chrome-stage" data-status="ready">
        <h1 className="chrome-title">{store.payload.lesson.title ?? 'Preview'}</h1>
        <p className="chrome-message">{store.payload.activities.length} pages</p>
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
