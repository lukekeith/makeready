/**
 * Every fixed ID of the fixture world (SPEC ui2-fixtures D3, D7, D15).
 *
 * Scheme: valid UUIDs `f1f1f1f1-<kind>-4000-8000-<n, 12 hex digits>`, where
 * <kind> is a per-model 4-hex group (`0003` = groups, …). Reset deletes by
 * these IDs, so nothing outside the fixture graph can ever be touched.
 */

export const FIXTURE_KIND = {
  user: '0001',
  organization: '0002',
  group: '0003',
  member: '0004',
  program: '0005',
  lesson: '0006',
  activity: '0007',
  enrollment: '0008',
  schedule: '0009',
  lessonProgress: '000a',
  videoProgress: '000b',
  membershipEvent: '000c',
  clientEvent: '000d',
  userRole: '000e',
  groupMember: '000f',
  memberOrganization: '0010',
  userPreference: '0011',
  media: '0012',
  mediaUsage: '0013',
  invite: '0014',
  // ui2-groups-browse D25 / T9: the group page's rows.
  joinRequest: '0015',
  feedActivity: '0016',
  event: '0017',
  scheduledActivity: '0018',
  video: '0019',
  readBlock: '001a',
  // ui2-enrollments-browse D22: saved enroll checklists.
  enrollmentDraft: '001b',
  // media-page D14: the Media page's tags.
  mediaTag: '001c',
  inviteEvent: '001d',
  // master-search D25: the search-home screen's posts, templates, program tags and recent results.
  post: '001e',
  template: '001f',
  programTag: '0020',
  recent: '0021',
  // text-activity Task 11: the enrollment layers' version-pointer content.
  programVersion: '0022',
  lessonVersion: '0023',
  contentActivity: '0024',
  // notes D19: the library-home screen's notes.
  studyNote: '0025',
  // memo-screens D19: the library-home and memo-detail screens' voice memos.
  voiceMemo: '0026',
  // poll-activity Task 6: the answered poll's responses.
  pollResponse: '0027',
  // write-activity Task 6: the answered write's responses.
  writeResponse: '0028',
} as const

export type FixtureKind = keyof typeof FIXTURE_KIND

const MAX_N = 0xffffffffffff

export function fixtureId(kind: FixtureKind, n: number): string {
  if (!Number.isInteger(n) || n < 0 || n > MAX_N) {
    throw new RangeError(`fixtureId: n must be an integer in [0, ${MAX_N}], got ${n}`)
  }
  return `f1f1f1f1-${FIXTURE_KIND[kind]}-4000-8000-${n.toString(16).padStart(12, '0')}`
}

export const FIXTURE_USER_EMAIL = 'fixtures@makeready.local'
export const FIXTURE_USER_ID = fixtureId('user', 1)
export const FIXTURE_ORG_ID = fixtureId('organization', 1)
export const FIXTURE_GROUP_IDS: string[] = [1, 2, 3].map((n) => fixtureId('group', n))
export const FIXTURE_MEMBER_IDS: string[] = Array.from({ length: 24 }, (_, i) => fixtureId('member', i + 1))
export const FIXTURE_PROGRAM_IDS = {
  days21: fixtureId('program', 1),
  days30: fixtureId('program', 2),
}
export const FIXTURE_ENROLLMENT_IDS: string[] = [1, 2, 3, 4].map((n) => fixtureId('enrollment', n))
/** ui2-members-browse T7: the Group-Leader fixture user (system Group Leader role) and the one group it created. */
export const FIXTURE_LEADER_EMAIL = 'fixtures-leader@makeready.local'
export const FIXTURE_LEADER_USER_ID = fixtureId('user', 2)
export const FIXTURE_LEADER_GROUP_ID = fixtureId('group', 4)
/** ui2-groups-browse D25: a group with no members, enrollments, schedules or history (the empty states). */
export const FIXTURE_EMPTY_GROUP_ID = fixtureId('group', 5)
/**
 * media-library D20: a second org, so the Media page's Source chip and Upload-to menu have two orgs
 * to offer. Owned by its own user (a user owns at most one org, and the fixture user's primary org
 * must stay FIXTURE_ORG_ID); FIXTURE_USER_ID holds the system Admin role in it.
 */
export const FIXTURE_ORG2_OWNER_EMAIL = 'fixtures-northside@makeready.local'
export const FIXTURE_ORG2_OWNER_USER_ID = fixtureId('user', 3)
export const FIXTURE_ORG2_ID = fixtureId('organization', 2)
/** Every fixture user — reset deletes exactly these (cascading the orgs they own). */
export const FIXTURE_USER_IDS: string[] = [FIXTURE_USER_ID, FIXTURE_LEADER_USER_ID, FIXTURE_ORG2_OWNER_USER_ID]

/**
 * staging-fixtures D1, D2: the New group world — its own user, org and group, in the n = 900 range so
 * no layer's id can collide. Not in FIXTURE_USER_IDS, so `full`'s reset never touches it (D16).
 */
export const FIXTURE_NEW_GROUP_USER_EMAIL = 'fixtures-new@makeready.local'
export const FIXTURE_NEW_GROUP_USER_ID = fixtureId('user', 900)
export const FIXTURE_NEW_GROUP_ORG_ID = fixtureId('organization', 900)
export const FIXTURE_NEW_GROUP_GROUP_ID = fixtureId('group', 900)

/**
 * text-activity Task 17: the walk's lessons. The editor's lesson holds a draft only; the player's is published
 * (version 1, `lessonVersionId`) and also has a draft (`draftVersionId`), so both reads have data (D22).
 */
export const ACTIVITIES_EDITOR_IDS = {
  programId: fixtureId('program', 210),
  lessonId: fixtureId('lesson', 210_001),
  lessonVersionId: fixtureId('lessonVersion', 210_001),
  /** cover-editor-polish D16: the second lesson, "Cover Samples" — a styled cover, then one text page. */
  coverLessonId: fixtureId('lesson', 210_002),
  coverLessonVersionId: fixtureId('lessonVersion', 210_002),
  /** cover-designs D10, D15: "Cover Samples — Plain", a new-shape cover with no image (the walk's step 2). */
  coverPlainLessonId: fixtureId('lesson', 210_003),
  coverPlainLessonVersionId: fixtureId('lessonVersion', 210_003),
  /** cover-designs D9, D10: "Cover Samples — Old layout", a cover stored raw as `top` (the walk's step 6). */
  coverLegacyLessonId: fixtureId('lesson', 210_004),
  coverLegacyLessonVersionId: fixtureId('lessonVersion', 210_004),
  /** text-themes D9, D10: "Text Theme Samples", six raw text pages for the walk's steps 1–7. */
  textThemeLessonId: fixtureId('lesson', 210_005),
  textThemeLessonVersionId: fixtureId('lessonVersion', 210_005),
}
export const ACTIVITIES_PLAYER_IDS = {
  programId: fixtureId('program', 211),
  lessonId: fixtureId('lesson', 211_001),
  lessonVersionId: fixtureId('lessonVersion', 211_001),
  draftVersionId: fixtureId('lessonVersion', 211_002),
}

/** bible-verse-picker Task 4: the picker's "used" lesson — one draft holding a D10 John 3:16b-18 activity and the legacy sample (D23). */
export const BIBLE_READER_IDS = {
  programId: fixtureId('program', 212),
  lessonId: fixtureId('lesson', 212_001),
  lessonVersionId: fixtureId('lessonVersion', 212_001),
}

/**
 * poll-activity Task 6 (D16): "Poll Samples" (program 213, published version 1 holding the answered poll, plus a draft
 * with all three), enrolled by the third base group. The 14 responders are layer-owned members (reset deletes them in
 * wipe.ts), all in that group.
 */
export const POLL_ACTIVITY_IDS = {
  programId: fixtureId('program', 213),
  lessonId: fixtureId('lesson', 213_001),
  lessonVersionId: fixtureId('lessonVersion', 213_001),
  draftVersionId: fixtureId('lessonVersion', 213_002),
  enrollmentId: fixtureId('enrollment', 213),
  scheduledLessonId: fixtureId('schedule', 213_001),
}
export const POLL_RESPONDER_COUNT = 14
export const POLL_MEMBER_IDS: string[] = Array.from({ length: POLL_RESPONDER_COUNT }, (_, i) => fixtureId('member', 213_001 + i))

/**
 * write-activity Task 6 (D17): "Write Samples" (program 214, published version 1 holding the answered write, plus a draft
 * with all four), enrolled by the Prayer Team. The 14 responders are layer-owned members (reset deletes them in
 * wipe.ts), all in that group.
 */
export const WRITE_ACTIVITY_IDS = {
  programId: fixtureId('program', 214),
  lessonId: fixtureId('lesson', 214_001),
  lessonVersionId: fixtureId('lessonVersion', 214_001),
  draftVersionId: fixtureId('lessonVersion', 214_002),
  enrollmentId: fixtureId('enrollment', 214),
  scheduledLessonId: fixtureId('schedule', 214_001),
}
export const WRITE_RESPONDER_COUNT = 14
export const WRITE_MEMBER_IDS: string[] = Array.from({ length: WRITE_RESPONDER_COUNT }, (_, i) => fixtureId('member', 214_001 + i))

/**
 * youtube-activity Task 8 (D21): "YouTube Samples" (program 215, an unpublished program holding one draft with four
 * YouTube activities) and "YouTube Editor Samples" (program 216, one draft with one empty YouTube). The cached
 * `YouTubeVideo` rows are keyed by video ID, so wipe.ts deletes them by `FIXTURE_YOUTUBE_VIDEO_IDS`.
 * `G-2e9mMf7E8` is the legacy ID the other fixtures use; it stays uncached on purpose.
 */
export const YOUTUBE_ACTIVITY_IDS = {
  programId: fixtureId('program', 215),
  lessonId: fixtureId('lesson', 215_001),
  draftVersionId: fixtureId('lessonVersion', 215_001),
}
export const YOUTUBE_EDITOR_IDS = {
  programId: fixtureId('program', 216),
  lessonId: fixtureId('lesson', 216_001),
  draftVersionId: fixtureId('lessonVersion', 216_001),
}
/**
 * activity-sort Task 1 (D17): "Sort Samples" (program 217, unpublished) has two draft lessons: day 1 holds nine
 * activities to reorder, day 2 holds one (no Sort activities in its menu).
 */
export const ACTIVITY_SORT_IDS = {
  programId: fixtureId('program', 217),
  lessonIds: [fixtureId('lesson', 217_001), fixtureId('lesson', 217_002)],
  draftVersionIds: [fixtureId('lessonVersion', 217_001), fixtureId('lessonVersion', 217_002)],
}
/**
 * lesson-sort Task 1 (D14): "Lesson Sort Samples" (program 218, unpublished) has eight draft lessons in day order, the
 * sixth with no activities; lessons and versions are 218001-218008, content activities start at 2180001.
 */
export const LESSON_SORT_IDS = {
  programId: fixtureId('program', 218),
  lessonIds: Array.from({ length: 8 }, (_, i) => fixtureId('lesson', 218_001 + i)),
  draftVersionIds: Array.from({ length: 8 }, (_, i) => fixtureId('lessonVersion', 218_001 + i)),
}
export const YOUTUBE_ACCEPTED_VIDEO_ID = 'GQI72THyO5I'
export const YOUTUBE_PRIVATE_VIDEO_ID = 'FixPrivate1'
export const YOUTUBE_LEGACY_VIDEO_ID = 'G-2e9mMf7E8'
export const FIXTURE_YOUTUBE_VIDEO_IDS: string[] = [YOUTUBE_ACCEPTED_VIDEO_ID, YOUTUBE_PRIVATE_VIDEO_ID]

export const FIXTURE_IDS = {
  user: FIXTURE_USER_ID,
  org: FIXTURE_ORG_ID,
  groups: FIXTURE_GROUP_IDS,
  members: FIXTURE_MEMBER_IDS,
  programs: FIXTURE_PROGRAM_IDS,
  enrollments: FIXTURE_ENROLLMENT_IDS,
  leaderUser: FIXTURE_LEADER_USER_ID,
  leaderGroup: FIXTURE_LEADER_GROUP_ID,
  emptyGroup: FIXTURE_EMPTY_GROUP_ID,
  org2: FIXTURE_ORG2_ID,
  activitiesEditor: ACTIVITIES_EDITOR_IDS,
  activitiesPlayer: ACTIVITIES_PLAYER_IDS,
  bibleReader: BIBLE_READER_IDS,
  pollActivity: POLL_ACTIVITY_IDS,
  writeActivity: WRITE_ACTIVITY_IDS,
  youtubeActivity: YOUTUBE_ACTIVITY_IDS,
  youtubeEditor: YOUTUBE_EDITOR_IDS,
  activitySort: ACTIVITY_SORT_IDS,
  lessonSort: LESSON_SORT_IDS,
}
