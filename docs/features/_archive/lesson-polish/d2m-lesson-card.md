# lesson-polish: d2m request (Task 1)

Source: docs/features/lesson-polish/SPEC.md. Every added input defaults to today's look. There is no Figma for this; the spec is the requirement. Rulings quoted below are the owner's (D-rows).

## Subjects
`C-020` (SectionHeader) and `C-063` (LessonCard) first, then `study-program-home`.

## C-020 SectionHeader (D4)
- `SectionHeader.Accessory.meta` gains `secondaryEnabled` (Bool, last argument, default true).
- With `secondaryEnabled` false the secondary glyph draws at 20% white (`Color.white.opacity(0.2)`), takes no tap, and VoiceOver reads "Sort, dimmed": the label is the plain "Sort" and the not-enabled trait supplies "dimmed" (the label never contains the word). True leaves every other `meta` header unchanged.
- Keep lesson-sort's `showsSortLessons`, `onSortLessons`, captions and `compositingGroup` (build-time risk F9).

## C-063 LessonCard (D5, D9, D13)
- Gains `onSort` (optional callback taking nothing, default nil) and `sortEnabled` (Bool, default true).
- With `onSort` set, the title row draws `arrow-up-down` at 24 immediately left of the dropdown glyph, 20 between the two glyphs, 44-high tap areas that do not overlap, top-aligned with the dropdown glyph. It is a sibling of the title button, never inside it.
- Enabled: `color-accent`, calls `onSort`. Disabled: 20% white and inert: the tap does nothing and never falls through to the title's `onOpen`.
- VoiceOver label "Sort lesson n activities"; disabled it also reads as dimmed.
- With `onSort` nil the card draws as today (group detail, enrollment home).
- Static `LessonCard.hidesTitle(_ title: String, header: Header) -> Bool`: true for a `.numbered` header when the trimmed title is empty or equals "Day n" for that card's own n, ignoring case; always false for `.linked`. (D9)
- When hidden: no title text, the meta stays at the trailing edge, the number draws as "DAY n" even with `showsDayLabel` false, and the title button's VoiceOver label reads "Day n, {meta}". (D9)
- The dropdown menu heading and the lesson preview's title row are unchanged by D9. (D13)

## study-program-home (D4, D5, D7)
- `State.lessonSortEnabled: [Bool]` (one per lesson, default empty; a missing entry is false); `onSortLesson: (Int) -> Void` (lesson index, default no-op).
- The Lessons header always passes the `arrow-up-down` secondary glyph; `showsSortLessons` keeps its name and default false and now means "the header's sort icon is enabled" (passed as `secondaryEnabled`).
- Every lesson card is passed `onSort` (calling `onSortLesson(index)`) and `sortEnabled` from `lessonSortEnabled`. The title block's tap keeps going to `onOpenLesson`.

## Captures (silent, no audio)
- C-020 with the icon muted.
- C-063 with the sort icon enabled, muted, and on a card whose title repeats its day, once with `showsDayLabel` false.
- Add the cases to `iphone/MakeReadyCaptureTests/{ViewRegistry,CaptureFixture}.swift`.
