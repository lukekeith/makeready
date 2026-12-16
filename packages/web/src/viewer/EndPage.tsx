import { postToHost } from '../host'

/** D3: a plain end: the lesson title, "End of lesson" and Close. No streak, no up-next. */
export function EndPage({ lessonTitle }: { lessonTitle: string }) {
  return (
    <section className="end-page">
      <h2 className="end-page-title">{lessonTitle}</h2>
      <p className="end-page-label">End of lesson</p>
      <button className="chrome-button" onClick={() => postToHost({ type: 'close' })}>Close</button>
    </section>
  )
}
