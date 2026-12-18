import { useState } from 'react'
import { pageStyle, pageTone, type PageStyle } from './text-metrics'

export interface PollDocument {
  background?: { color?: string }
  /** The theme's resolved ink, accent and font; drawn only when present (D43). */
  style?: PageStyle
  content: {
    prompt: { text: string }
    description?: { text: string }
    options: { id: string; label: string }[]
    multiple?: boolean
  }
}

/**
 * A poll page, drawn as the iPhone draws it (C-163 in PollActivityScreen): the question, the description when it isn't
 * blank, the choose hint, then a C-047 row per answer — its title, then the radio ring (a ring for both one and several
 * choices, poll-activity Decided 3). Choosing works (owner 2026-12-16); nothing is recorded or sent.
 */
export function PollPage({ document }: { document: PollDocument }) {
  const { content } = document
  const [chosen, setChosen] = useState<string[]>([])
  const several = Boolean(content.multiple)
  const question = content.prompt.text.trim()
  const description = content.description?.text?.trim()
  const styled = pageStyle(document.style)
  const choose = (id: string) => setChosen((prev) => several
    ? (prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id])
    : [id])
  return (
    <div className={`poll-page${styled.className}`} data-testid="poll-page" data-tone={pageTone(document.style, document.background?.color)} style={{ background: document.background?.color, ...styled.vars }}>
      <div className="poll-body">
        <div className="poll-prompt">
          <h2 className="poll-question">{question}</h2>
          {description ? <p className="poll-description">{description}</p> : null}
        </div>
        <p className="poll-hint">{several ? 'Choose all that apply' : 'Choose one answer'}</p>
        <div className="poll-options" role={several ? 'group' : 'radiogroup'} aria-label={question}>
          {content.options.map((option) => (
            <button
              key={option.id}
              type="button"
              data-testid="poll-option"
              role={several ? 'checkbox' : 'radio'}
              aria-checked={chosen.includes(option.id)}
              className="poll-option"
              onClick={() => choose(option.id)}
            >
              <span className="poll-option-title">{option.label}</span>
              <span className="poll-option-glyph" aria-hidden="true" />
            </button>
          ))}
        </div>
      </div>
    </div>
  )
}
