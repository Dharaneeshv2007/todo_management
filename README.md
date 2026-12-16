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

Tasks exist only in memory and are cleared when the app process ends. A
permanent repository can be added later by implementing `TodoRepository`.

## Validation

Run `flutter analyze` and `flutter test` from this directory.
