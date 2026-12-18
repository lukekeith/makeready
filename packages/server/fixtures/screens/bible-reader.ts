/**
 * bible-reader layer (bible-verse-picker Task 4): the lesson whose "used" passages the picker draws (D16). "Bible Picker
 * Samples" (program 212, unpublished) has one lesson holding a draft with two bible activities — a D10 John 3:16b-18
 * activity (locked scripture + citation, one highlight, passage with offsets) and the legacy converter-shaped sample
 * with no `reference` (D23). `ids.bibleReader` names it. Reads only base ids, never touches ctx.rand, creates no org,
 * user or group.
 *
 * It also makes Psalm 23 readable in the KJV where there is no API.Bible key (lesson-theme-picker, agent walk round 1):
 * the KJV's version row, so "KJV" resolves, and the chapter in the content cache, so the reader and a reference search
 * serve it. Both are the rows the server itself writes after a real fetch, keyed by API.Bible's ids — upserted, so a
 * reset never duplicates them and the wipe has nothing to delete.
 */
import { bibleDocument, canvasBibleDocument, scriptureBlock, textBlock, textObject } from '../activity-documents.js'
import { lessonId } from '../base.js'
import type { FixtureContext } from '../context.js'
import { BIBLE_READER_IDS as IDS, FIXTURE_ORG_ID, FIXTURE_USER_ID, fixtureId } from '../ids.js'
import { writeVersions } from '../lesson-content.js'
import { CHAPTER_CACHE_VERSION } from '../../src/services/bible-chapter.js'

const ACTIVITY_BASE = 2_120_000

// ENGKJV John 3:16b-18 after D9 normalization; verse 16 starts at its word "that" (offset 28 of the verse).
const SCRIPTURE_TEXT = [
  'that he gave his only begotten Son, that whosoever believeth in him should not perish, but have everlasting life.',
  'For God sent not his Son into the world to condemn the world; but that the world through him might be saved.',
  'He that believeth on him is not condemned: but he that believeth not is condemned already, because he hath not believed in the name of the only begotten Son of God.',
].join('\n')
const HIGHLIGHTED = 'everlasting life'
const HIGHLIGHT_START = SCRIPTURE_TEXT.indexOf(HIGHLIGHTED)

const reference = {
  start: { book: 43, chapter: 3, verse: 16, offset: 28 },
  end: { book: 43, chapter: 3, verse: 18 },
  translation: 'ENGKJV',
}
const passage = { bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 18, startOffset: 28, translation: 'ENGKJV' }

function d10Document() {
  return bibleDocument(
    [
      textBlock({ id: 'o2', role: 'citation', text: 'John 3:16b-18 ENGKJV', font: 'classic', color: '#000000', size: 14 }),
      scriptureBlock({
        id: 'o1',
        text: SCRIPTURE_TEXT,
        font: 'classic',
        color: '#000000',
        size: 18,
        startNumber: 16,
        reference,
        highlights: [{ id: 'h1', start: HIGHLIGHT_START, end: HIGHLIGHT_START + HIGHLIGHTED.length }],
      }),
    ],
    [passage],
    // bible-activity-defaults D8: the defaults a new Bible activity gets — black Playfair Display (`classic`) on white.
    { color: '#FFFFFF' }
  )
}

/**
 * D23: the converter-shaped sample — scripture-looking text with no `reference`, ordinary text in the editor.
 * Canvas on purpose (activity-preview-edit D14): it is the page the conversion walk converts.
 */
function legacyDocument() {
  return canvasBibleDocument(
    [
      textObject({ id: 'o1', role: 'scripture', text: '16 For God so loved the world, that he gave his only Son.', font: 'serif', size: 26, y: 440 }),
      textObject({ id: 'o2', role: 'citation', text: 'John 3:16', size: 14, weight: 700, y: 560 }),
    ],
    [{ bookNumber: 43, chapterStart: 3, verseStart: 16, chapterEnd: 3, verseEnd: 16 }]
  )
}

/** API.Bible's id for the King James (Authorised) Version — the iPhone's built-in list names the same one. */
export const BIBLE_READER_KJV_ID = 'de4e12af7f28f599-02'

// Psalm 23, KJV (public domain), as the chapter cache holds a parsed chapter.
const PSALM_23 = [
  'The LORD is my shepherd; I shall not want.',
  'He maketh me to lie down in green pastures: he leadeth me beside the still waters.',
  "He restoreth my soul: he leadeth me in the paths of righteousness for his name's sake.",
  'Yea, though I walk through the valley of the shadow of death, I will fear no evil: for thou art with me; thy rod and thy staff they comfort me.',
  'Thou preparest a table before me in the presence of mine enemies: thou anointest my head with oil; my cup runneth over.',
  'Surely goodness and mercy shall follow me all the days of my life: and I will dwell in the house of the LORD for ever.',
].map((text, i) => ({ verse: i + 1, text }))

const DAY_MS = 24 * 60 * 60 * 1000

async function seedPsalm23(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  const now = new Date()
  // A row that is already there is the server's own and stays as it is. A new one is written already expired:
  // translation codes resolve from expired rows too, and the versions list still refreshes from API.Bible where it can.
  await prisma.apiBibleVersion.upsert({
    where: { apiBibleId: BIBLE_READER_KJV_ID },
    create: {
      apiBibleId: BIBLE_READER_KJV_ID,
      abbreviation: 'engKJV',
      name: 'King James (Authorised) Version',
      language: 'eng',
      popularity: 80,
      isActive: true,
      cachedAt: now,
      expiresAt: now,
    },
    update: {},
  })
  const chapter = {
    responseJson: JSON.stringify(PSALM_23),
    verseCount: PSALM_23.length,
    cachedAt: now,
    expiresAt: new Date(now.getTime() + 14 * DAY_MS),
  }
  const cacheKey = `chapter:${CHAPTER_CACHE_VERSION}:${BIBLE_READER_KJV_ID}:PSA.23`
  await prisma.bibleContentCache.upsert({
    where: { cacheKey },
    create: { cacheKey, bibleId: BIBLE_READER_KJV_ID, contentType: 'chapter', copyright: null, ...chapter },
    update: chapter,
  })
}

export async function full(ctx: FixtureContext): Promise<void> {
  const { prisma } = ctx
  await seedPsalm23(ctx)
  await prisma.studyProgram.create({
    data: {
      id: IDS.programId,
      name: 'Bible Picker Samples',
      days: 1,
      creatorId: FIXTURE_USER_ID,
      leaderId: FIXTURE_USER_ID,
      organizationId: FIXTURE_ORG_ID,
      createdAt: ctx.daysAgo(1),
    },
  })
  await prisma.lesson.create({ data: { id: lessonId(212, 1), programId: IDS.programId, position: 1 } })
  await writeVersions(
    ctx,
    [
      {
        id: IDS.lessonVersionId,
        lessonId: IDS.lessonId,
        number: 1,
        status: 'DRAFT',
        title: 'Day 1',
        estimatedSeconds: 300,
        activities: [
          { id: fixtureId('contentActivity', ACTIVITY_BASE + 1), activityKey: 'fixture-bible-1', kind: 'bible', title: 'John 3:16b-18', document: d10Document(), unthemed: 'the defaults a new Bible page gets (bible-screens.db.test.ts pins them)' },
          { id: fixtureId('contentActivity', ACTIVITY_BASE + 2), activityKey: 'fixture-bible-2', kind: 'bible', title: 'Bible', document: legacyDocument() },
        ],
      },
    ],
    ctx.daysAgo(1)
  )
}
