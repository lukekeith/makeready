# calendar-home: lesson card and day-page lesson stack

Reference: `docs/features/calendar-lessons/SPEC.md` (decisions D1-D4, D6, D7, D8, D9). Only the calendar-home DAY PAGE changes. The week view and month grid are unchanged (D9).

## New component: lesson card (D1, D3, D4)
- A circular avatar on the leading edge, loaded from a cover URL, then two single-line text rows, each with a tail ellipsis.
- Line 1 is the program name. Line 2 is `Day <n> · <group>` (D3).
- Fallback (D6): program name "" -> line 1 is the event title; line 2 is `<group>` alone when the day number is 0, else `Day <n> · <group>`.
- Avatar (D4): cover URL "" or an image that fails to load -> the card's placeholder avatar state (a designed state of the card, reachable through props alone).
- Tapping a card does nothing (D7): no onTap action.

## Day-page stack (D2)
- Every event whose type is `"lesson"` on the shown day renders as one lesson card. Every other type keeps its current rendering.
- The cards form one stack pinned at the top of the day page, above C-120's hour grid and below the subtitle hairline.
- Lesson events leave BOTH the all-day chip row and the timed hour grid, whatever their start time. Other events keep their chips and blocks.
- The stack shows the first 2 cards, ordered by line 1, then group, then input order (the screen gets no event ids; input already follows the server's id-final order), in code-unit order (plain String `<`, not locale compare).
- With more than 2 cards, a "+N more" control expands the stack to all cards (N = cards hidden). It collapses again when the day changes.

## State (D8)
New `CalendarHomeScreen.State` arrays, parallel to the existing event arrays, each declared with a default of `[]` so existing previews, fixtures and `CalendarHomeMapper` compile unchanged:
- `eventProgramNames: [String]` ("" = null)
- `eventCoverURLs: [String]` ("" = null)
- `eventDayNumbers: [Int]` (0 = null)

## Pure helper
A pure static `CalendarHomeScreen.lessonLines(programName: String, title: String, dayNumber: Int, group: String) -> (String, String)` returning the card's two lines, implementing D3 and D6 exactly, so it is unit-testable.

## Captures
Register fixtures and capture: a day with 1 lesson; a day with 4 lessons collapsed; the same day expanded; a lesson with no cover. Captures must make no sound.
