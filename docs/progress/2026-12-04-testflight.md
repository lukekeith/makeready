This build adds Polls to the lesson editor. Leaders can add a poll to a lesson, write a question with 2–6 answers, choose how members respond, then edit or delete it. Members can't answer polls yet (that comes later), so please try polls on a test lesson, not one your group is using. It also darkens the camera during the recording countdown and includes several server fixes.

**Adding a poll**
Tapping Poll in the new-activity menu now creates the poll and goes straight to the Edit poll screen.
How to test: open a lesson → add an activity → Poll → you should land on "Edit poll" with two empty answers. Tap Back without changing anything → you should see the "New Poll" page with a grey question-mark icon and "Tap to edit", with an arrow below it.

**Editing a poll**
Edit poll has a question (marked "required"), a description ("optional"), 2–6 answers, and three settings: Members can choose (one or several answers), Response required, and Show results.
How to test:
1. Type a question and two answers → "Done" at the top right lights up. Tap it → it saves and returns to the poll page, which shows your poll.
2. While typing, a purple check appears at the top right and pushes Done to the left. Tap the check → the keyboard closes.
3. Tap + to add answers (it disappears at 6). Drag an answer by its handle to reorder. Swipe an answer left → Delete. There's no swipe at 2 answers, since a poll needs at least two.
4. Change the settings, save, and reopen → they should stay the way you left them.
Done stays dim until there's a change and the poll has a question and two answers.

**The poll page and thumbnails**
Tapping anywhere on a poll page opens Edit poll. The poll's thumbnail in the lesson's activity rail and on the program home is a small picture of the poll itself, on one solid background.
How to test: edit a poll and save → its thumbnail should update to show the question and answers. An empty poll's thumbnail should show the New Poll page.

**Previewing a lesson**
Previewing a lesson that has a poll shows the poll page read-only.
How to test: in the lesson editor, open the preview → the poll appears, and tapping it does nothing.

**Deleting a poll**
How to test: on the study program's home page, touch and hold a poll's thumbnail in its lesson → Delete → confirm → it should be removed. A poll members have already answered can't be edited, and its delete confirmation says how many members answered.

**Recording countdown**
The camera preview now dims while the countdown before recording runs, so the number and the teleprompter are easier to read. The recorded video isn't dimmed.
How to test: record a video → during the 3-2-1 the preview should be darker, then return to normal when recording starts.

**Also:** saving edits to a note no longer fails. The Library loads more items when you scroll past the first page. Group engagement and enrollment stats load correctly again.

Please focus testing on adding, editing and deleting a poll (especially Done, the keyboard check, reordering and swipe-to-delete), poll thumbnails in the activity rail, and the recording countdown.
