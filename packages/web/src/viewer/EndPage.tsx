import { hasHost, postToHost } from '../host'

/**
 * D3: a plain end — the lesson title, "End of lesson" and Close (only inside the app, D14); no streak, no up-next. Owner 2026-12-16: a checkmark in a
 * 160 × 160 circle (2 px strokes) draws in above the title each time the page arrives (the pager's `data-active`), and Close
 * is the page action button (C-048, prominent) at the foot of the page, as the iPhone's end page (C-136) places it.
 */
export function EndPage({ lessonTitle }: { lessonTitle: string }) {
  return (
    <section className="end-page">
      <div className="end-page-body">
        <svg className="end-check" width="160" height="160" viewBox="0 0 160 160" aria-hidden="true">
          {/* r 79 keeps the 2 px stroke inside the 160 box; rotated so the circle draws from 12 o'clock, clockwise. */}
          <circle className="end-check-circle" cx="80" cy="80" r="79" fill="none" strokeWidth="2" transform="rotate(-90 80 80)" />
          <path className="end-check-mark" d="M52 82 L72 102 L110 62" fill="none" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
        <div className="end-page-titles">
          <h2 className="end-page-title">{lessonTitle}</h2>
          <p className="end-page-label">End of lesson</p>
        </div>
      </div>
      {hasHost() && <button className="page-action-button" onClick={() => postToHost({ type: 'close' })}>Close</button>}
    </section>
  )
}
