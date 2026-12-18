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

Tasks can also contain one level of subtasks. Subtasks support descriptions,
statuses, priorities, due dates, editing, deletion, completion, and reordering.
Checklist progress is displayed as a percentage and never changes the parent
task's status: completing a parent remains an explicit user action. Editing a
parent preserves its checklist, and duplicating it creates fresh, pending
subtasks. Checklist templates can be saved and applied during task editing;
templates and tasks remain in memory only.

Tasks exist only in memory and are cleared when the app process ends. A
permanent repository can be added later by implementing `TodoRepository`.

## Validation

Run `flutter analyze` and `flutter test` from this directory.
