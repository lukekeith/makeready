import { railWindow } from '@makeready/viewer-core'
import { forwardRef } from 'react'

/** 01 §8's position indicator. Indicator only: it takes no touches. The pager sets `--rail-thumb`, `data-thumb` and `data-visible` on it each frame. */
export const Rail = forwardRef<HTMLDivElement, { active: number; pageCount: number }>(function Rail({ active, pageCount }, ref) {
  const { start, slots } = railWindow({ active, pageCount })
  return (
    <div ref={ref} className="rail" data-testid="rail" data-active={active} data-visible="false" data-thumb="false" aria-hidden="true">
      {Array.from({ length: slots }, (_, slot) => {
        const page = start + slot
        const distance = Math.abs(page - active)
        return (
          <span key={page} className={distance === 0 ? 'rail-capsule' : 'rail-dot'} data-distance={distance}>
            {distance === 0 ? <span className="rail-thumb" /> : null}
          </span>
        )
      })}
    </div>
  )
})
