import type { HeightMode } from '../viewer/stage'

/** D7: Full screen / In browser. The caller renders it only when the payload says `preview: true` (D38). */
export function HeightToggle({ mode, onChange }: { mode: HeightMode; onChange: (mode: HeightMode) => void }) {
  return (
    <button className="chrome-button height-toggle" onClick={() => onChange(mode === 'browser' ? 'full' : 'browser')}>
      {mode === 'browser' ? 'Full screen' : 'In browser'}
    </button>
  )
}
