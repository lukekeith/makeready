Version 2.4.0 adds Preview lesson, a quick way for leaders to play a lesson the way members will see it, and fixes the crash when choosing a background photo from the library. Text themes, Bible themes and cover designs now load from MakeReady's servers instead of being built into the app, and the lesson viewer now lays out text exactly as the lesson editor does.

**Preview lesson**
Each lesson's chevron menu on a study program's home now has Preview lesson (eye icon). It plays the lesson in the viewer, cover first, without creating a draft or saving anything.
How to test:
1. Open a study program → tap the chevron next to a day's lesson → Preview lesson.
2. Swipe up through every page to the end, then tap Close.
Correct: the lesson plays from its cover in order and matches the editor's Preview mode; afterwards the lesson is unchanged (no new draft, no saved answers). The calendar's lesson menu → Preview still opens the same viewer.

**Choosing a background no longer crashes**
Adding a background from the library on an activity or cover theme crashed whenever the photo grid showed only MakeReady's photos (an organization with no photos of its own, or Source narrowed to MakeReady).
How to test: Edit a lesson → a cover or themed activity → background → choose from the library. Also try Home → Media → Source → keep only MakeReady.
Correct: the grid opens every time and a photo can be picked and applied.

**Themes and covers from the server**
Text themes, Bible themes and cover designs now come from MakeReady's servers, so new themes can arrive without an app update.
How to test: Open lessons with themed text pages, a Bible page and a designed cover, in the editor, the lesson thumbnails and Preview. Open the theme and cover pickers.
Correct: everything looks exactly as in the previous build and the pickers list the same themes. Also try right after launching on a slow connection: themes still appear once loaded, never blank pages.

**Viewer text matches the editor**
The viewer now measures text the way the editor's canvas does, so line breaks and page heights match.
How to test: Compare a long text page in the editor's Preview mode with the same page in Preview lesson.
Correct: identical line breaks, nothing cut off, and a page taller than the screen scrolls.

**Also**
The viewer bounces gently when you swipe past its first or last page.

Please focus testing on choosing background photos, Preview lesson across several lessons (with a Bible page, a video and a designed cover), and themed pages and covers in the editor and viewer.
