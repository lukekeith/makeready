// A cover is not content: wherever the leader app decides whether a lesson
// has content or how many activities it has, an activity of kind `cover`
// is not counted (lesson-covers-everywhere D15).

interface KindedActivity {
  kind?: string | null
}

export function isCoverActivity(activity: KindedActivity): boolean {
  return activity.kind === 'cover'
}

export function contentActivityCount(activities: KindedActivity[]): number {
  return activities.filter((a) => !isCoverActivity(a)).length
}
