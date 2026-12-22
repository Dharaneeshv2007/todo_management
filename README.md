# Todo MVP

Flutter todo management app with in-memory task data.

## Architecture

- `lib/models/` contains immutable task models and typed priority, category,
  filter, and sort values.
- `lib/controllers/` owns task state and CRUD operations.
- `lib/repositories/` separates the repository contract from the in-memory
  implementation.
- `lib/services/` contains searching, filtering, and sorting behavior.
- `lib/screens/` and `lib/widgets/` contain app screens and reusable UI.

Tasks support typed priorities and statuses, categories, schedule dates and
times, estimates, notes, tags, important/favourite/pinned flags, duplication,
quick actions, and undoable deletion. The task list includes overdue, due-today,
upcoming, and recently modified views.

Task organization includes case-insensitive search across titles, descriptions,
categories, projects, tags, priorities, statuses, and due dates, plus a
clearable in-memory recent-search list. Search, status/date/priority flags,
project/category/tag selections, and sorting can be combined; filter
configurations can be saved, applied, and removed for the current app session.
Sort options include creation/update recency, due dates, priority, title,
estimated duration, and completion state. Smart views include My Day, Next 7
Days, Important, Favourites, Overdue, Recently Added, and Recently Completed.
Tasks can be archived and excluded from the normal task list.

The Eisenhower Matrix provides four manual quadrants and an Unassigned section.
Users explicitly assign each task to a quadrant; the app does not infer or
automatically assign urgency or importance. Search history and saved filters,
like tasks and other app data, are in-memory only.

Productivity tools include a lifecycle-aware Pomodoro timer (25-minute focus,
5-minute short break, 15-minute long break, and custom sessions), task-linked
focus records, pausable task time tracking, daily task plans, daily/weekly
targets, completion metrics, and productive-day and goal streaks. Timers pause
when the app is backgrounded or the productivity screen is closed. All
productivity records and plans are in-memory and are cleared when the app ends.

Tasks support all-day scheduling, start and due times, estimated duration,
completion timestamps, overdue detection, and quick rescheduling. Recurrence
rules cover daily, weekday, weekly, selected weekdays, monthly, selected day of
month, yearly, and custom intervals, with optional end dates or repetition
limits. Completion creates the next occurrence in the same in-memory series;
the original task is retained and generated occurrences are de-duplicated.
Reminder rules can calculate multiple enabled reminder times per task, but
actual notifications are not connected: the notification service is an
explicitly unconfigured abstraction pending a platform plugin and permission
integration. Calendar views include today, tomorrow, week, month, and upcoming
deadlines.

Tasks can also contain one level of subtasks. Subtasks support descriptions,
statuses, priorities, due dates, editing, deletion, completion, and reordering.
Checklist progress is displayed as a percentage and never changes the parent
task's status: completing a parent remains an explicit user action. Editing a
parent preserves its checklist, and duplicating it creates fresh, pending
subtasks. Checklist templates can be saved and applied during task editing;
templates and tasks remain in memory only.

Projects can be created, edited, archived, and safely deleted. Deleting a
project keeps its tasks and removes only their project assignment. Projects
include color, icon, deadline, task counts, and completion progress. Tasks can
be filtered by project, category, or tag. Categories include Personal, Work,
College, Health, Shopping, and General, and can be extended with custom
categories; a category with assigned active or recently deleted tasks cannot
be deleted, and the General category is retained for quick-created tasks.
Tags are reusable, task assignments support multiple tags, and tag search and
usage counts are available. Project, category, and tag metadata exist only in
memory.

Tasks exist only in memory and are cleared when the app process ends. A
permanent repository can be added later by implementing `TodoRepository`.

## Validation

Run `flutter analyze` and `flutter test` from this directory.
