This build is a bug-fix release built from your V2.0 feedback. It fixes library search and the + button, enrollment rows and scheduling, the lesson editor (thumbnails, text editing, keyboard), the text boxes on edit pages, layouts on smaller phones, and what you see when an SMS invite can't be sent.

**Library search and +**
A search with no matches now says there are no results instead of spinning or showing an error. The + button opens the add menu.
How to test: Library → search for nonsense → you should see a no-results state. Tap + → you should get Video, Memo and Note.

**Opening an enrollment**
Tapping an enrollment row on a study program now opens that enrollment.
How to test: open a study program that has enrollments → tap one → its enrollment page should open.

**Enrolling a group**
The schedule step now counts only published lessons. If enrolling fails, you see the server's actual reason. A group can't be enrolled twice in the same program while the first enrollment is still running.
How to test: enroll a group in a program → check the lesson count on the schedule step matches the published lessons. Try enrolling the same group in the same program again → you should get a clear "already enrolled" message, and no second enrollment.

**Lesson editor**
Activity thumbnails now load. Tapping existing text reliably shows the cursor and keyboard. Editing pauses while the Background/Actions rail is open and resumes when it closes, and the rail can grow taller. Adding a Bible passage no longer fails on the first try.
How to test: open a lesson with image/video activities → the thumbnails should appear. Tap text several times → the keyboard should come up every time. Open and close the rail while editing → the keyboard should come back. Add a Bible passage → it should be added the first time.

**Text boxes on edit pages**
The page title stays below the status bar and the box keeps its full height with the keyboard up. Holding the spacebar to move the cursor now works in long text.
How to test: Groups → a group → Description → paste several paragraphs → hold the spacebar and slide up a line or two → the cursor should move a line at a time, not jump to the top. Type fast → no letters should be dropped.

**SMS invites**
SMS invites aren't supported yet. Instead of an error, the invite screen now shows a warning, "SMS invite unavailable", a short explanation, and a Done button.
How to test: a group → invite a member → enter a name and phone number → Send → you should see the warning page, not a success checkmark or an error banner.

**Smaller phones**
The login, edit-cover, enrollment-schedule and calendar screens now fit without clipping on smaller iPhones.
How to test: on a non-Max iPhone, open each of these → nothing should be cut off or overlap.

**Also:** the memo recorder can now be swiped down to dismiss, like the action menus.

Please focus testing on the lesson editor (text editing and the rail), long text in the Description box, enrolling a group, and SMS invites.
