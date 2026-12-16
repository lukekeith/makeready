import { describe, expect, it } from 'vitest'
import { dateLine } from './CoverPage'

const now = new Date(2026, 11, 16, 10) // Wed 16 Dec 2026, device time

describe('the cover date line', () => {
  it('draws Day N for the day format', () => {
    expect(dateLine({ format: 'day' }, 3, null, now)).toEqual({ text: 'Day 3', isDay: true })
  })

  it('draws today in the device time zone when the scheduled date is null (D28)', () => {
    expect(dateLine({ format: 'monthDay' }, 1, null, now)?.text).toBe('Dec 16')
    expect(dateLine({ format: 'weekday' }, 1, null, now)?.text).toBe('Wednesday')
    expect(dateLine({ format: 'year' }, 1, null, now)?.text).toBe('2026')
    expect(dateLine({ format: 'monthYear' }, 1, null, now)?.text).toBe('Dec 2026')
  })

  it('draws the scheduled instant when there is one', () => {
    const noon = new Date(2027, 2, 5, 12).toISOString()
    expect(dateLine({ format: 'monthDay' }, 1, noon, now)?.text).toBe('Mar 5')
  })

  it('is hidden when invisible, and a day line with no day draws nothing', () => {
    expect(dateLine({ visible: false, format: 'day' }, 1, null, now)).toBeNull()
    expect(dateLine({ format: 'day' }, null, null, now)).toBeNull()
  })

  it('falls back to the stored text, else the day', () => {
    expect(dateLine({ text: 'Day 1' }, 1, null, now)).toEqual({ text: 'Day 1', isDay: true })
    expect(dateLine({ text: 'Kickoff' }, 1, null, now)).toEqual({ text: 'Kickoff', isDay: false })
    expect(dateLine({}, 4, null, now)).toEqual({ text: 'Day 4', isDay: true })
  })
})
