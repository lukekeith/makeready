import { useState } from 'react'

export interface WriteDocument {
  background?: { color?: string }
  content: {
    prompt: { text: string }
    description?: { text: string }
    placeholder?: string | null
  }
}

/** A write page. Typing works, labelled Preview; the text stays on the page and is never sent (§web). */
export function WritePage({ document }: { document: WriteDocument }) {
  const { content } = document
  const [text, setText] = useState('')
  return (
    <div className="input-page" data-testid="write-page" style={{ background: document.background?.color }}>
      <p className="input-page-label">Preview</p>
      <h2 className="input-page-prompt">{content.prompt.text}</h2>
      {content.description?.text ? <p className="input-page-description">{content.description.text}</p> : null}
      <textarea
        className="write-field"
        aria-label={content.prompt.text}
        placeholder={content.placeholder ?? undefined}
        value={text}
        onChange={(e) => setText(e.target.value)}
      />
    </div>
  )
}
