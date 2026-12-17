import { useState } from 'react'

export interface WriteDocument {
  background?: { color?: string }
  content: {
    prompt: { text: string }
    description?: { text: string }
    placeholder?: string | null
  }
}

/** C-166 §4: the placeholder copy is fixed, not a prop — the document's own `placeholder` is not drawn, as on the iPhone. */
const PLACEHOLDER = 'Enter your thoughts'

/**
 * A write page, drawn as the iPhone draws it (C-166 in WriteActivityScreen): the title, the description when it isn't
 * blank, then the caret and "Enter your thoughts". Typing works in place (owner 2026-12-16); the text stays on the page and
 * is never sent.
 */
export function WritePage({ document }: { document: WriteDocument }) {
  const { content } = document
  const [text, setText] = useState('')
  const [focused, setFocused] = useState(false)
  const title = content.prompt.text.trim()
  const description = content.description?.text?.trim()
  return (
    <div className="write-page" data-testid="write-page" style={{ background: document.background?.color }}>
      <div className="write-prompt">
        <h2 className="write-title">{title}</h2>
        {description ? <p className="write-description">{description}</p> : null}
      </div>
      <div className="write-input">
        {/* C-166's static caret, until the field takes focus and draws its own. */}
        {text === '' && !focused ? <span className="write-caret" aria-hidden="true" /> : null}
        <textarea
          className="write-field"
          aria-label={title}
          placeholder={PLACEHOLDER}
          rows={1}
          value={text}
          onChange={(e) => {
            setText(e.target.value)
            grow(e.currentTarget)
          }}
          onFocus={() => setFocused(true)}
          onBlur={() => setFocused(false)}
        />
      </div>
    </div>
  )
}

/** The field grows with what is typed, so the page never shows a box. */
function grow(field: HTMLTextAreaElement) {
  field.style.height = 'auto'
  field.style.height = `${field.scrollHeight}px`
}
