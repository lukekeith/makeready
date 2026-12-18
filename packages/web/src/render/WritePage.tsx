import { useCallback, useEffect, useRef, useState } from 'react'
import { pageStyle, pageTone, type PageStyle } from './text-metrics'

export interface WriteDocument {
  background?: { color?: string }
  /** The theme's resolved ink, accent and font; drawn only when present (D43). */
  style?: PageStyle
  content: {
    prompt: { text: string }
    description?: { text: string }
    placeholder?: string | null
  }
}

/** C-166 §4: the placeholder copy is fixed, not a prop — the document's own `placeholder` is not drawn, as on the iPhone. */
const PLACEHOLDER = 'Enter your thoughts'

/** How far above the keyboard the last line of the text stays. */
const KEYBOARD_MARGIN = 16

/** How far the page moves up so the field's last line stays `margin` above the visible bottom; 0 while it already does. */
export function keyboardShift(input: { fieldBottom: number; visibleBottom: number; margin: number }): number {
  return Math.max(0, input.fieldBottom + input.margin - input.visibleBottom)
}

/**
 * A write page, drawn as the iPhone draws it (C-166 in WriteActivityScreen): the title, the description when it isn't
 * blank, then the caret and "Enter your thoughts". Typing works in place (owner 2026-12-16); the text stays on the page and
 * is never sent. The keyboard covers the page's bottom: nothing moves when it comes up, and the page moves up only as the
 * text reaches it (`keyboardShift`). A tap anywhere on the page puts the caret in the field (`data-tap-focus`, the pager).
 */
export function WritePage({ document }: { document: WriteDocument }) {
  const { content } = document
  const styled = pageStyle(document.style)
  const [text, setText] = useState('')
  const [focused, setFocused] = useState(false)
  const fieldRef = useRef<HTMLTextAreaElement>(null)
  const bodyRef = useRef<HTMLDivElement>(null)
  const shift = useRef(0)
  const title = content.prompt.text.trim()
  const description = content.description?.text?.trim()

  /** Moves the page up just enough for the field's last line to clear the keyboard, or back down when it is gone. */
  const place = useCallback(() => {
    const field = fieldRef.current
    const body = bodyRef.current
    if (!field || !body) return
    const vv = window.visualViewport
    const visibleBottom = vv ? vv.offsetTop + vv.height : window.innerHeight
    const editing = window.document.activeElement === field
    const next = editing ? keyboardShift({ fieldBottom: field.getBoundingClientRect().bottom + shift.current, visibleBottom, margin: KEYBOARD_MARGIN }) : 0
    if (next === shift.current) return
    shift.current = next
    body.style.transform = next ? `translate3d(0, ${-next}px, 0)` : ''
  }, [])

  useEffect(() => {
    const vv = window.visualViewport
    vv?.addEventListener('resize', place)
    vv?.addEventListener('scroll', place)
    window.addEventListener('resize', place)
    return () => {
      vv?.removeEventListener('resize', place)
      vv?.removeEventListener('scroll', place)
      window.removeEventListener('resize', place)
    }
  }, [place])

  return (
    <div className={`write-page${styled.className}`} data-testid="write-page" data-tap-focus="" data-tone={pageTone(document.style, document.background?.color)} style={{ background: document.background?.color, ...styled.vars }}>
      <div ref={bodyRef} className="write-body">
        <div className="write-prompt">
          <h2 className="write-title" data-testid="write-title">{title}</h2>
          {description ? <p className="write-description">{description}</p> : null}
        </div>
        <div className="write-input">
          {/* C-166's static caret, until the field takes focus and draws its own. */}
          {text === '' && !focused ? <span className="write-caret" aria-hidden="true" /> : null}
          <textarea
            ref={fieldRef}
            className="write-field"
            aria-label={title}
            placeholder={PLACEHOLDER}
            rows={1}
            value={text}
            onChange={(e) => {
              setText(e.target.value)
              grow(e.currentTarget)
              place()
            }}
            onFocus={() => {
              setFocused(true)
              place()
            }}
            onBlur={() => {
              setFocused(false)
              place()
            }}
          />
        </div>
      </div>
    </div>
  )
}

/** The field grows with what is typed, so the page never shows a box. */
function grow(field: HTMLTextAreaElement) {
  field.style.height = 'auto'
  field.style.height = `${field.scrollHeight}px`
}
