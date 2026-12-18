# Local fixtures

A resettable fixture world for walking UI 2.0 screens locally (SPEC:
`docs/features/ui2-fixtures/SPEC.md`). One org, **MakeReady Fixtures**, owned by
**Fixture Leader** (`fixtures@makeready.local`).
A second user, **Nathan Hughes** (`fixtures-leader@makeready.local`), holds the system Group Leader
role and created one group, **Prayer Team**. Your own local org and data are never read
or touched: reset deletes only rows under the fixed IDs below.

## Run it

```bash
docker exec makeready-server npm run fixtures:reset            # wipe + seed, scenario full
docker exec makeready-server npm run fixtures:reset -- empty   # base world only, Home zeroed
docker exec makeready-server npm run fixtures:seed             # seed only; fails if the fixture user exists
```

From the host (the agent walk env does this): `cd server && NODE_ENV=development
DATABASE_URL=postgresql://postgres:postgres@localhost:5434/<db> DIRECT_URL=<same> npm run fixtures:reset`.

The container mounts `server/fixtures/` and `server/package.json` (root `docker-compose.yml`).
After this feature first lands, run `docker compose up -d --build server` once; after that, layer
edits need no restart. A change to `package.json` dependencies still needs that rebuild.

It refuses (exit 1) unless `NODE_ENV` is `development` or `test` **and** `DATABASE_URL` (and
`DIRECT_URL`, when set) points at `postgres`, `localhost` or `127.0.0.1`. It also exits 1 on an
unknown scenario (listing the available ones), when the fixture user already exists under
`fixtures:seed`, and when the analytics refresh never ran. On success it prints row counts per table.

Then, in an iPhone dev build on Local: Profile → Local identity → **Fixtures**.

### Staging

The guard has exactly one more way through. With `NODE_ENV` still `development` or `test`, it admits
a run when `FIXTURES_TARGET=staging`, `DATABASE_URL` and `DIRECT_URL` are both set, and each URL's
`host:port` equals `FIXTURES_STAGING_DB_ENDPOINT` (which must include a port: Railway's public
proxies are shared hostnames told apart by port). Anything else, such as a production-looking host,
the same host on another port or an unset `DIRECT_URL`, is refused with the text above.

The **Reset Staging Fixtures** workflow (`.github/workflows/reset-staging-fixtures.yml`) runs it:
nightly at 08:00 UTC for both fixtures, and on `workflow_dispatch` with input `fixture` = `full`,
`new-group` or `all` (`all` runs `full`, then `new-group`, and stops on the first failure). One
concurrency group keeps runs from overlapping, and the job stops after 30 minutes. It needs three
GitHub secrets: `STAGING_DATABASE_URL`, `STAGING_DIRECT_URL` and `FIXTURES_STAGING_DB_ENDPOINT`.
With any unset, a scheduled run skips with a notice and passes, and a manual run fails naming them.
Images are on there, in staging's own `makeready-staging` bucket on the `staging-images` Railway service (`assertFixtureBucket` refuses any other).

A reset is not one transaction: a failed run leaves a partial fixture until the next good run.

## Scenarios

`full` (default) runs `base.ts` and every screen layer's `full`. `empty` runs `base.ts` only. A
screen adds `sparse` / `extreme` exports when its spec lists those states; the runner offers a
scenario as soon as one layer implements it.

`sparse` (ui2-members-edit T5) = base + `screens/shared-edit-field.ts`, the only layer that exports
it. That layer replays `members-home` and `members-profile` `full` (so the Group-Leader session
still lists the three Prayer Team members and Nathan Hughes reads "Group leader"), then nulls
`gender`, `birthday`, `address`, `emergencyContactName` and `emergencyContactPhone` on member 16
(`SPARSE_MEMBER_INDEX`, one of the Prayer Team three): the edit pages open on their "Not set" /
empty states. Home's dashboard layer does not run under `sparse`, so Home reads as empty.
`docker exec makeready-server npm run fixtures:reset -- sparse`.

### What `full` makes non-empty on Home

`screens/home-dashboard.ts` (home-dashboard-data D1, D12, D17): Overview (~700 completions, the
current 24 days above the previous 24), Activity's scheduled and completed columns, every day card
for the past 7 days (5–40 min sittings in morning, midday and evening bands; today's only after
~07:15 Chicago), Sessions for every range, Engagement (10 of 24 members caught up → 42%, the rest
1–5 lessons behind) and Following (the fixture user's `dashboard.followedEnrollments` preference =
enrollments 2–4, two programs). The preference row cascades with the fixture user.

**Six months of history** (owner ruling 2026-10-25): each group also has back-to-back past
enrollments of the two base programs (one lesson per day) from today−182 up to the day before its
earliest base enrollment (−48 / −29 / −20), so Activity's scheduled and completed columns and the
day cards have data on every day from today−182 through today. Caught-up members complete every
history lesson on its day (Engagement stays 10 of 24, 42%); the other 14 skip a fixed 10–25% of
them. History sittings are 5–40 min (a LESSON_OPENED, plus a resume open at the mid-point when
longer than 28 min so the session stays whole, and the completion) and carry **no video progress**,
so total video time stays exactly 40 h. Because group 1's and 2's history reaches into
Overview's previous 24-day window (−47…−24), that window now holds 547 completions (was 240) and
the 24-day trend is no longer positive. History ids: enrollments `enrollment` n 10…, schedules
`schedule` n = enrollment n × 1000 + day, progress/events `lessonProgress`/`clientEvent` n ≥ 1,000,000.

### What `full` makes non-empty on Members

`base.ts` + `screens/members-home.ts` + `screens/members-profile.ts` (ui2-members-browse D13, T7):
every member has an email (`first.last@example.org`), a birthday (ages 19–67), a gender, a
two-line city address and an emergency contact name and phone; 13 of 24 have a d2m avatar photo
when images are on (the set's avatars are all men, so 5 women carry one), the rest show initials.
The list leads with joins of today, yesterday, 4 days, 1 and 2 weeks and 40 days ago; James
Carter, Emily Price and Sarah Griffin are in two groups (their base group + Prayer Team). Nathan
Hughes (member 7) is linked to the Group-Leader user, so his Role reads "Group leader". Hannah Jenkins (member 10, no fixture avatar) is linked to a Google account whose picture is James Carter's placed avatar URL, so her avatar tap shows the Google-only menu (image-framing-editor D4); with images off her googlePicture is null.

Group-Leader session for the walk (the iPhone's Local identity offers only Fixtures):
`curl -s -X POST http://localhost:3010/auth/dev-login -H 'Content-Type: application/json' -d '{"email":"fixtures-leader@makeready.local"}'`
— it lists exactly the three Prayer Team members and gets 404 for anyone else.

### What `full` makes non-empty on Groups

`base.ts` + `screens/groups-home.ts` + `screens/groups-detail.ts` (ui2-groups-browse D19, D25): the
list shows five groups (Empty Group is base group 5 — no members, enrollments or history, for every
empty line). Tuesday Men's Group is the rich group: two pending join requests (Ruth Hamilton, Esther
Graham), today's and tomorrow's lesson each with a YouTube, a video and a READ thumbnail, and a
Timeline with every kind — requests (−1, −2 days), cover (−3), breakfast at Corner Bakery (−5), Sophia
Powell left (−6), settings (−10), joined (−20), base joins (−62…−59), created (−75). Its day rail is
base + home-dashboard: enrollment 1 (−48…−19) and 4 (−13…+7) leave −18…−14 at 0 lessons.

### What `full` makes non-empty on Enrollments

`screens/enrollments-home.ts` + `screens/enrollment-home.ts` (ui2-enrollments-browse D22): the list's
Active reads base enrollments 2–4 plus the Prayer Team's "Foundations of Faith" (enrollment 950,
−10…+10, invite 07:30, three members, thumbnails on days 1–3 — the detail walk); Upcoming reads the
Prayer Team's "Walking Through John" from +5 (enrollment 960); Completed reads base enrollment 1,
home-dashboard's history and groups-enroll-program's "Romans in 12 Days"; Draft reads two drafts —
Women's Bible Study + "Walking Through John" (group and program only, `Draft · 2/6`, started by
Fixture Leader) and Young Adults + "Foundations of Faith" (every row set, lesson dates from 3 days
ago, so the app's stale-start rule reads `Draft · 5/6`, started by Nathan Hughes). The Prayer Team
makes Nathan Hughes the second group creator in the Leaders filter. Neither layer adds member
progress; base enrollment 4's progress (home-dashboard) is spread over days.

`screens/search-home.ts` — master-search D25: rows of every search type sharing the word `Grace` (program + tag + lesson, an exact-title post, an org template, events and a recurring series, an untitled post, a photo and a video tagged `romans`) on the third base group, plus six recents for the fixture user.

`screens/library-home.ts` — notes in each date bucket plus (memo-screens D19) 5 voice memos for the fixture user, one per Library preview state (ready, pending, failed, none, ready).

`screens/memo-detail.ts` — memo-screens D19: gives the 1 h `ready` memo 3 transcript segments and uploads its short committed `audio/memo-detail.m4a` to the walk bucket once (same switches as images).

`screens/media-home.ts` — 360 library photos over 3 years for the Media page (media-page D14); empty without base images. The Backgrounds source it shows (six, `images/backgrounds/`) comes from the reset's image step and needs R2 like every fixture image.

### What `full` makes non-empty on the activity picker

`screens/activity-new.ts` (program-lesson-add-activity D18): "Lesson Rail Samples" (program 200, 3 days)
has lessons with 2 (READ + USER_INPUT), 1 (READ) and 0 activities and estimated minutes 3, 5 and none, so the
program page's rail shows a full row, a short row and the "+" card alone, and the picker's strip shows each
lesson's activities plus the placeholder. "Single Lesson Study" (program 201, 1 day) has one empty lesson, so
its lesson menu omits Delete lesson. Both are in the fixture org, created and led by the fixture user.

### What `full` makes non-empty on the activity sort page

`screens/activity-sort.ts` (activity-sort D17): "Sort Samples" (program 217, 2 days, unpublished, in the fixture org, created and
led by the fixture user) has two draft lessons and nothing published. Day 1 holds nine activities (text, text, Bible, text,
video, text, Bible, text, text), titled Welcome, Opening prayer, John 3:16, Big idea, Watch, Think it over, John 1:3, Try this
week and Closing prayer, each with its own line or verse so the previews are told apart by eye. Day 2 holds one text, so its
menu has no Sort activities. Content activity ids are 2170001–2170009 and 2170011; sample media starts at 2170000.

### What `full` makes non-empty on the lesson sort page

`screens/lesson-sort.ts` (lesson-sort D14): "Lesson Sort Samples" (program 218, 8 days, unpublished, in the fixture org, created and
led by the fixture user) has eight draft lessons and nothing published: Start here, Grace meets us first, Who is your neighbour?,
Learning to forgive the people who have hurt us the most (long enough to truncate), Write it down, Rest day, Light in the dark and
Looking back. Their activities, in day order, are text+Bible, Bible+text+poll, poll+text, text+write+Bible+poll, write, none
(Rest day, the empty card), Bible+text+write and text+poll, each with its own title and line, verse or question so every first
page differs. Lessons and versions are 218001-218008; content activity ids are 2180001-2180017 (keys `fixture-lesson-sort-1`-`17`).
No media, org, user or group is created.

### What `full` makes non-empty on the lesson theme picker

`screens/lesson-theme-sheet.ts` (lesson-theme-picker D30, D50): "Lesson Theme Samples" (program 219, 3 days, unpublished, in the
fixture org) has three draft lessons; the first two have no theme and the last is in `evergreen`, with the cover the server builds
for it (D31) on the `river` stock Background. `study-program-home` gives the first two lessons of "Foundations of Faith" the
themes `evergreen` and `morning-prayer` (covers rewritten the same way); `poll-activity` and `write-activity` each add one styled
page (Evergreen's ink, accent and font, marked `lessonTheme`). Base seeds the nine stock Backgrounds (`STOCK_BACKGROUND_KEYS`) in
the MakeReady org; with fixture images off their rows exist but name no picture in a bucket.

### What `full` makes non-empty on the poll screens

`screens/poll-activity.ts` (poll-activity D16; `screens/poll-editor.ts` reads the same world and adds nothing): "Poll Samples"
(program 213, published) has one lesson whose draft holds a filled poll (question, description, 3 answers), an empty poll
(D13 empty document) and a poll answered by 14 members, so the editor opens it locked. The answered poll is also in
published version 1, used by the third base group's one-lesson enrollment 213. The 14 responders are layer-owned
members (`member` n 213001…, in the third base group only; wipe.ts deletes them).

### What `full` makes non-empty on the write screens

`screens/write-activity.ts` (write-activity D17; `screens/write-editor.ts` reads the same world and adds nothing): "Write Samples"
(program 214, published) has one lesson whose draft holds a filled write (title, description, response required), an empty
write (D8 empty document), a legacy-shaped write (a canvas `textObject` prompt, D9) and a write answered by 14 members, so the
editor opens it locked. The answered write is also in published version 1, used by the Prayer Team's one-lesson enrollment 214.
The 14 responders are layer-owned members (`member` n 214001…, in the Prayer Team only, so Prayer Team has 17 members; wipe.ts deletes them).

### What `full` makes non-empty on the YouTube screens

`screens/youtube-activity.ts` (youtube-activity D21; `screens/youtube-editor.ts` adds its own one-activity lesson): "YouTube Samples"
(program 215, unpublished) has one draft lesson holding four YouTube activities — filled (BibleProject "Genesis" `GQI72THyO5I`),
empty, legacy ID-only (`G-2e9mMf7E8`, deliberately uncached) and the Genesis video with `startSeconds: 90`. Cached `YouTubeVideo`
rows: `GQI72THyO5I` (accepted; its cover is the bundled `assets/youtube-genesis.jpg`, uploaded to R2 under `youtube-covers/` through
`images.ts`, so only where fixture images are placed) and `FixPrivate1` (`unavailableReason: 'private'`). "YouTube Editor Samples"
(program 216) holds one empty YouTube for the walk's paste, which resolves keyless through the cached rows (D23). wipe.ts deletes
the two cached rows by video ID. No network.

`new-group` (staging-fixtures D2) is a separate world, not a layer: user `fixtures-new@makeready.local`
(Owner of org **New Group Fixtures**) with one active group, **My First Group**, and no members,
programs, enrollments, events, posts or media. `docker exec makeready-server npm run fixtures:reset -- new-group`.
It lives in `new-group.ts` with its own wipe, which removes rows under its org (including ones a tester
added) but keeps member rows, minus their org and group links. `full` never touches its ids, and
`reset -- new-group` then `reset -- full` leaves both worlds intact.

## Covers and themes

Both are automatic. `writeVersions` runs every version through `dressVersion` (`dressing.ts`) first: a version with no
`cover` page gains one at position 1, and every `text` canvas page and `bible` flow page with no `theme` key gets a theme.
The design and each theme come from a hash of the lesson id or the page's `activityKey`, so a reset always writes the
same lessons. Pictures are used only when the fixture Backgrounds exist (images on).

To opt a page out, set `unthemed: '<reason>'` on its `ActivitySeed`; to opt a study out of its covers and themes, set
`bare: '<reason>'` on its `VersionSeed`s. Neither flag is stored. The list is closed and tested
(`dressing.db.test.ts`): the text-themes walk pages 1, 2, 5 and 6, `fixture-bible-1`, and Romans in 12 Days.

`fixtures/themes.ts` copies the app's catalogue (`TextTheme.swift`, `BibleThemeCatalog.swift`) and must follow it; a
drift test compares the id sets.

## Layers

`index.ts` → `base.ts` → every file in `screens/`, in filename order, all sharing one
`FixtureContext`. A screen layer **reads** base entities from `ctx.created` and must not create
orgs, users or groups of its own. Every row it creates takes a fixed ID. A layer must not run code
at import time: the runner loads every layer before the guard runs, so only its exported scenario
functions may touch the database.

## FixtureContext

| Member | What it is |
|---|---|
| `ctx.now` | the run's `Date`; every timestamp derives from it |
| `ctx.today` | `now`'s America/Chicago date, `YYYY-MM-DD` |
| `ctx.prisma` | the generated Prisma client |
| `ctx.ids` | the base fixed IDs (`user`, `org`, `groups`, `members`, `programs`, `enrollments`) |
| `ctx.rand` | seeded PRNG — `next()`, `int(min, max)`, `shuffle(items)`; same sequence every reset |
| `ctx.created` | what base made: `user`, `org`, `groups`, `members`, `groupMembers`, `programs`, `lessons`, `activities`, `enrollments`, `schedules` |
| `ctx.daysAgo(n)` | Chicago noon `n` days ago (negative = future) |
| `ctx.atLocalHour(date, h)` | wall-clock hour `h` (fractional ok) on `date`'s Chicago day |
| `ctx.dateOf(offset)` | Chicago date `offset` days from today |
| `ctx.at(offset, h)` | wall-clock hour `h` on that day |

**Dates come from `ctx.now`, never literals** — literal dates age out of every window. Put
activity in the 07:00–21:00 Chicago band so it lands on the same calendar day on any US device.

## Fixed IDs

`fixtureId(kind, n)` in `ids.ts` → `f1f1f1f1-<kind>-4000-8000-<n as 12 hex>`. Kinds: `0001` user,
`0002` org, `0003` groups, `0004` members, `0005` programs, `0006` lessons, `0007` activities,
`0008` enrollments, `0009` schedules, `000a` lesson progress, `000b` video progress, `000c`
membership events, `000d` client events, `000e` user roles, `000f` group members, `0010` member
orgs, `0011` user preferences, `0015` join requests, `0016` feed activities, `0017` events, `0018`
scheduled activities, `0019` videos, `001a` read blocks, `001b` enrollment drafts, `001c` media tags, `001e` posts, `001f` templates, `0020` program tags, `0021` recent results, `0027` poll responses, `0028` write responses. A new kind gets the next free code. Rows that hang off a fixture
member, group, program or the fixture user are deleted by reset's cascade; anything else needs a
line in `wipe.ts`. The Group-Leader user is `user` n 2 and its group `group` n 4; the Empty Group is `group` n 5; the members-home
memberships are `groupMember` n 25–27. Reset deletes both users (`FIXTURE_USER_IDS`).

## A new screen layer

Every feature that wires a UI 2.0 screen into the iPhone app adds `screens/<screen-id>.ts` (the id
as in `docs/ui2/screens/`), whose `full` makes every section it wires non-empty:

```ts
/** <screen-id> layer: what this screen reads, and which section each block fills. */
import type { FixtureContext } from '../context.js'
import { FIXTURE_ORG_ID, fixtureId } from '../ids.js'

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma, created } = ctx
  // Read base entities from ctx.created; never create orgs, users or groups (D2).
  const members = created.members.slice(0, 5)
  // One fixed-ID row per thing the screen renders, dated from ctx — never a literal date.
  await prisma.clientEvent.createMany({
    data: members.map((member, i) => ({
      id: fixtureId('clientEvent', 100_000 + i), // clear of other layers' n ranges, or add a kind
      eventType: 'LESSON_OPENED',
      occurredAt: ctx.at(-(i + 1), 9),
      memberId: member.id,
      organizationId: FIXTURE_ORG_ID,
    })),
  })
}
// A screen whose spec lists sparse / extreme states also exports `sparse` / `extreme`.
```

Run `cd server && npx tsc --noEmit -p fixtures` and `npm run fixtures:reset`; add a test under
`__tests__/` for the numbers the screen's spec promises.

## Host notes

`server/bin/atlas` is absent in git worktrees; use a global `atlas`. `npm run db:seed` and
`migrate:*` go through dotenv and read `server/.env`.

## Images (home-dashboard-data D22, fixture-real-uploads)

`fixtures:reset` seeds images as **real content**: the files go to the server's R2 bucket under the
keys a real upload uses, and the rows are shaped as that upload writes them — only the way they got
there differs.

| What | Stored as (the endpoint it mirrors) |
|---|---|
| 3 group covers, 2 program covers | `groups/group-<id>-<stamp>` / `programs/program-<id>-<stamp>` JPEG + WebP ladder; `coverImageUrl` = its R2 URL; a Media row "<name> - Cover Image" (source `auto_capture`) + its `GROUP_COVER`/`PROGRAM_COVER` usage (`POST /api/groups/:id/cover-image`, `/api/programs/:id/cover-image`) |
| 12 library photos | `library/library-<fixtureUserId>-<stamp>` ladder, Media row source `direct` (`POST /api/media`) |
| 13 member avatars | a 512px WebP at `avatars/members/<id>/<stamp>.webp` → `Member.profilePicture`, no Media row (`POST /api/members/:id/avatar`) |

`<stamp>` is a 13-digit number derived from the image's bytes, so a reset uploads only what the
bucket lacks, and a refreshed image gets a new key.

**Source.** The 30 originals live in `fixtures/images/` (≤1200px JPEGs + `manifest.json`: the
selection and each image's d2m title, alt and colour), committed — a reset never contacts d2m and
works in the container, on the host and in agent walks. `npm run fixtures:images:refresh` (on the
host, d2m running) re-pulls the selection from the d2m `makeready` image set; commit the result.

**Failure is loud.** Missing R2 settings (`R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`,
`R2_BUCKET_NAME`, `R2_PUBLIC_URL`), an upload error or a missing file fails the reset. It refuses the
production bucket (`makeready` / `images.makeready.org`), so a local reset needs its own bucket (`makeready-dev`). `FIXTURE_IMAGES=off` skips images on
purpose; images are off under vitest unless `FIXTURE_IMAGES=on`. The one exception: with **no** R2
setting at all — the agent walk env, which never sees `server/.env` — images are skipped with a
warning and the rest of the graph seeds; `FIXTURE_IMAGES=on` turns that back into a failure.
