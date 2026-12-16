import { useState } from 'react'

export interface PollDocument {
  background?: { color?: string }
  content: {
    prompt: { text: string }
    description?: { text: string }
    options: { id: string; label: string }[]
    multiple?: boolean
  }
}

/** A poll page. Choosing works, labelled Preview; nothing is recorded or sent (§web). */
export function PollPage({ document }: { document: PollDocument }) {
  const { content } = document
  const [chosen, setChosen] = useState<string[]>([])
  const choose = (id: string) => setChosen((prev) => content.multiple
    ? (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id])
    : [id])
  return (
    <div className="input-page" data-testid="poll-page" style={{ background: document.background?.color }}>
      <p className="input-page-label">Preview</p>
      <h2 className="input-page-prompt">{content.prompt.text}</h2>
      {content.description?.text ? <p className="input-page-description">{content.description.text}</p> : null}
      <div className="poll-options" role={content.multiple ? 'group' : 'radiogroup'} aria-label={content.prompt.text}>
        {content.options.map((option) => (
          <button
            key={option.id}
            type="button"
            data-testid="poll-option"
            role={content.multiple ? 'checkbox' : 'radio'}
            aria-checked={chosen.includes(option.id)}
            className="poll-option"
            onClick={() => choose(option.id)}
          >
            {option.label}
          </button>
        ))}
      </div>
    </div>
  )
}
