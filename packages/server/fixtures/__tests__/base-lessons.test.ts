import { describe, expect, it } from 'vitest'
import { PROGRAMS, VIDEO_SECONDS, activityId, baseLessonActivities, baseLessonHeading, videoActivityKey } from '../base.js'
import { fixtureId } from '../ids.js'
import { studyLessons } from '../study-content.js'

describe('base lessons', () => {
  it('each shape merges with the three kept pages', () => {
    expect([1, 2, 3, 4, 5, 6].map((day) => baseLessonActivities(2, day).map((a) => a.kind))).toEqual([
      ['text', 'video', 'bible', 'write'],
      ['text', 'video', 'write'],
      ['bible', 'video', 'poll', 'text', 'write'],
      ['text', 'video', 'youtube', 'write'],
      ['bible', 'video', 'text', 'poll', 'write'],
      ['text', 'video', 'write'],
    ])
    const day3 = baseLessonActivities(2, 3)
    expect(day3.map((a) => a.activityKey)).toEqual(
      [activityId(2, 3, 4), videoActivityKey(2, 3), activityId(2, 3, 5), activityId(2, 3, 1), activityId(2, 3, 3)])
    expect(day3[0].id).toBe(fixtureId('contentActivity', 20034))
  })

  it('every base lesson keeps one text-keyed, one video and one write page from the old set', () => {
    for (const p of PROGRAMS) for (let day = 1; day <= p.days; day++) {
      const pages = baseLessonActivities(p.index, day)
      const byKey = new Map(pages.map((a) => [a.activityKey, a]))
      expect(byKey.get(activityId(p.index, day, 1))?.kind).toBe('text')
      expect(byKey.get(activityId(p.index, day, 3))?.kind).toBe('write')
      expect(byKey.get(videoActivityKey(p.index, day))).toMatchObject({ kind: 'video', estimatedSeconds: VIDEO_SECONDS })
      expect(pages.filter((a) => a.kind === 'video')).toHaveLength(1)
    }
    expect(baseLessonHeading(2, 3)).toEqual({ title: studyLessons('Walking Through John')[2].title, coverSubtitle: 'John 3' })
  })
})
