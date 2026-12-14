import { describe, expect, it } from 'vitest'
import { contentActivityCount, isCoverActivity } from './lesson-content'
import { mapActivity, type ApiActivity } from './leader-program.store'

describe('lesson content', () => {
  it('a cover-only lesson has no content activities', () => {
    expect(contentActivityCount([{ kind: 'cover' }])).toBe(0)
    expect(contentActivityCount([{ kind: 'cover' }, { kind: 'text' }, { kind: null }])).toBe(2)
    expect(isCoverActivity({ kind: 'cover' })).toBe(true)
    expect(isCoverActivity({})).toBe(false)
  })

  it('mapActivity carries the wire kind', () => {
    expect(mapActivity({ id: 'a1', kind: 'cover' } as ApiActivity).kind).toBe('cover')
    expect(mapActivity({ id: 'a2' } as ApiActivity).kind).toBeNull()
  })
})
