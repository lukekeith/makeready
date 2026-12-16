# Lesson Activities Architecture

Cross-app reference for how lesson activities work across the server and the iPhone app. (The
legacy web app's activity files left the repo with it; a copy is at `~/www/makeready-legacy/`.)

---

## Activity Types

There are **three** activity types today (with YOUTUBE as the planned fourth):

| Type | Purpose | Key Fields |
|------|---------|------------|
| `READ` | Scripture/text reading with rich content blocks | readBlocks[], sourceReferences[], themeId |
| `VIDEO` | Uploaded video (Cloudflare Stream) | videoId (FK), videoUrl (HLS playback URL) |
| `USER_INPUT` | Study prompts with optional help panel | title, helpTitle, helpDescription, helpIcon, isHelpEnabled, passageReference |
| `YOUTUBE` | External YouTube video (planned) | youtubeUrl, youtubeVideoId, youtubeStartSeconds, youtubeEndSeconds |

**Note:** SOAP, OIA, DBS, and HEAR are study method variants within `USER_INPUT`, not separate activity types. They use the `passageReference` field and differ only in how help text/prompts are configured.

### Where Types Are Defined

| Location | File | Notes |
|----------|------|-------|
| Server (Prisma) | `packages/server/prisma/schema.prisma` line 47 | `enum TemplateActivityType { USER_INPUT, READ, VIDEO }` |
| iPhone | `packages/iphone/MakeReady/Pages/Manage/Program/Models/StudyModels.swift` line 744 | `enum ActivityType` with all cases |

---

## Data Flow

### Lifecycle of an Activity

```
LessonTemplate
└── LessonTemplateActivity (defines structure: type, orderNumber, title)
        │
        │ (program created → template activities copied)
        ▼
StudyProgram
└── Lesson (one per day)
    └── LessonActivity (editable by leader)
            │
            │ (enrollment created → activities snapshotted)
            ▼
        ScheduledLessonActivity (per-group copy)
            │
            │ (member progresses through lesson)
            ▼
        MemberActivityProgress (startedAt, completedAt)
        MemberVideoProgress (watchedSeconds, watchPercentage, completedAt at 90%)
```

### Key Relationships

- **LessonActivity** belongs to a **Lesson** (via `lessonId`)
- **LessonActivity** optionally belongs to a **Video** (via `videoId`) for VIDEO type
- **LessonActivity** has many **ActivityReadBlock** records (for READ type)
- **LessonActivity** has many **ActivitySourceReference** records (scripture passages)
- **ScheduledLessonActivity** mirrors LessonActivity but is tied to a **LessonSchedule** (enrollment-specific)

---

## CRUD Endpoints

### Admin Activity Management

| Method | Endpoint | Purpose |
|--------|----------|---------|
| POST | `/admin/api/programs/:programId/lessons/:lessonId/activities` | Create activity |
| PATCH | `/admin/api/activities/:activityId` | Update activity fields |
| DELETE | `/admin/api/activities/:activityId` | Delete activity |
| POST | `/admin/api/programs/:programId/lessons/:lessonId/reorder-activities` | Reorder activities |
| POST | `/admin/api/activities/:activityId/reset` | Reset activity content |

### Read Blocks (READ type sub-resource)

| Method | Endpoint | Purpose |
|--------|----------|---------|
| POST | `/admin/api/activities/:activityId/read-blocks` | Add block |
| PATCH | `/admin/api/activities/:activityId/read-blocks/:blockId` | Update block |
| DELETE | `/admin/api/activities/:activityId/read-blocks/:blockId` | Delete block |
| PATCH | `/admin/api/activities/:activityId/read-blocks/reorder` | Reorder blocks |

### Source References (scripture passages)

| Method | Endpoint | Purpose |
|--------|----------|---------|
| POST | `/admin/api/activities/:activityId/source-references` | Add reference |

### Member Progress

| Method | Endpoint | Purpose |
|--------|----------|---------|
| GET | `/api/member/lessons` | List member's lessons |
| GET | `/api/member/lessons/:lessonScheduleId` | Lesson detail with activities |
| POST | `/api/member/activities/:activityId/progress` | Save progress + notes |
| GET | `/api/member/activities/:activityId/progress` | Get progress |
| POST | `/api/member/activities/:activityId/submit` | Submit response (start, complete) |
| POST | `/api/member/activities/:activityId/video-progress` | Save video watch progress |
| GET | `/api/member/activities/:activityId/video-progress` | Get video watch progress |

### Create Activity Payload

```json
{
  "activityType": "READ | VIDEO | USER_INPUT | YOUTUBE",
  "title": "Activity title"
}
```

### Update Activity Payload (type-specific fields)

```json
{
  "title": "string",
  "isHelpEnabled": "boolean",
  "helpTitle": "string?",
  "helpDescription": "string?",
  "helpIcon": "string? (SF Symbol name)",

  "readContent": "string? (READ type)",
  "videoUrl": "string? (VIDEO type)",
  "videoId": "string? (VIDEO type)",
  "passageReference": "string? (USER_INPUT study methods)",
  "youtubeUrl": "string? (YOUTUBE type)",
  "youtubeStartSeconds": "number? (YOUTUBE type)",
  "youtubeEndSeconds": "number? (YOUTUBE type)"
}
```

---

## Rendering by App

### iPhone — Leader Editor

**File:** `packages/iphone/MakeReady/Pages/Manage/Program/EditDay.swift`

Switches on activity type to show type-specific editor:
- `.read` → `EditReadActivityPage` (multi-block editor with Bible selection)
- `.userInput` → `EditUserInputActivityPage` (title + help text form)
- `.video` → `VideoActivityPicker` (select from video library)
- `.youtube` → `EditYouTubeActivityPage` (planned — URL paste + preview)

**Add menu:** `packages/iphone/MakeReady/Components/Navigation/AddActivityMenu.swift` — bottom sheet with activity type cards.

### iPhone — Member Lesson Flow

Activities rendered within scheduled lesson views using the `ScheduledActivity` model. Video activities use AVPlayer (Cloudflare HLS). YouTube will need WKWebView or deep-link to YouTube app.

---

## Key Files

### Server

| File | Purpose |
|------|---------|
| `packages/server/prisma/schema.prisma` | Database models: LessonActivity, ScheduledLessonActivity, Video, progress models |
| `packages/server/src/routes/programs.ts` | Program + lesson + activity creation |
| `packages/server/src/routes/activity-progress.ts` | Member progress, video progress, note submission |
| `packages/server/src/routes/member-lessons.ts` | Member lesson list/detail |
| `packages/server/src/services/activity.ts` | Activity ledger tracking |
| `packages/server/src/services/member-progress.service.ts` | Progress + completion logic |
| `packages/server/src/services/notes.service.ts` | Study notes linked to activities |

### iPhone

| File | Purpose |
|------|---------|
| `packages/iphone/MakeReady/Pages/Manage/Program/Models/StudyModels.swift` | Activity models + ActivityType enum |
| `packages/iphone/MakeReady/Pages/Manage/Program/EditDay.swift` | Lesson editor (switches on type) |
| `packages/iphone/MakeReady/Components/Navigation/AddActivityMenu.swift` | Add activity type menu |
| `packages/iphone/MakeReady/State/Actions/ProgramActions.swift` | Activity CRUD actions |
| `packages/iphone/MakeReady/Components/Card/CardLessonActivity.swift` | Activity card display |

---

## Checklist: Adding a New Activity Type

When adding a new activity type, update all of the following:

### 1. Server (Database + API)
- [ ] Add to `TemplateActivityType` enum in `packages/server/prisma/schema.prisma`
- [ ] Add type-specific fields to `LessonActivity` model
- [ ] Add same fields to `ScheduledLessonActivity` model
- [ ] Run Prisma migration
- [ ] Handle new type in activity create/update routes
- [ ] Add any new service logic (e.g., metadata fetching)
- [ ] Ensure scheduled activity copy includes new fields

### 2. iPhone (Leader + Member)
- [ ] Add case to `ActivityType` enum in `StudyModels.swift`
- [ ] Add option to `AddActivityMenu.swift`
- [ ] Create editor page (e.g., `EditNewTypeActivityPage.swift`)
- [ ] Add case to `EditDay.swift` switch statement
- [ ] Handle in member lesson flow rendering
- [ ] Add to `ProgramActions.swift` if new API calls needed

### 3. Progress Tracking
- [ ] Determine completion criteria (e.g., 90% video watched, block finished)
- [ ] Ensure `MemberActivityProgress` or `MemberVideoProgress` handles it
- [ ] Update `checkAndUpdateLessonCompletion()` if needed

---

## YouTube Activity Specification

### Leader Settings

| Setting | Required | Default | Purpose |
|---------|----------|---------|---------|
| YouTube URL | Yes | — | Any youtube.com or youtu.be link |
| Start Time | No | 0 (beginning) | Skip intro, jump to content |
| End Time | No | None (full video) | Stop before irrelevant content |
| Loop | No | OFF | Repeat for meditation/worship |

**Always applied (not configurable):**
- `rel=0` — no related video suggestions
- `modestbranding=1` — minimize YouTube branding
- Privacy-enhanced mode (`youtube-nocookie.com`) — no viewer tracking

### Auto-populated from oEmbed (server-side)

When leader pastes a YouTube URL, the server fetches metadata:
- Video title → used as activity title if leader doesn't set one
- Thumbnail URL → stored for card display
- Channel name → shown as attribution

**oEmbed endpoint:** `https://youtube.com/oembed?url={url}&format=json` (no API key needed)

### URL Formats to Support

```
https://www.youtube.com/watch?v=VIDEO_ID
https://youtu.be/VIDEO_ID
https://www.youtube.com/embed/VIDEO_ID
https://youtube.com/watch?v=VIDEO_ID&t=90  (extract start time)
```

### Completion Criteria

Same as VIDEO: mark complete when member has watched >= 90% of the video duration (respecting start/end time bounds).

### Mobile Considerations

- **Web client:** Standard YouTube iframe embed works fine
- **iPhone:** Use WKWebView with `youtube-nocookie.com` embed. If playback fails (Error 150/153), fall back to opening in YouTube app via `youtube://` deep link or Safari
- **Progress tracking:** YouTube IFrame Player API `onStateChange` events + `getCurrentTime()` method, bridged to native via JavaScript message handlers
