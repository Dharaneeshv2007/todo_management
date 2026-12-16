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

Tasks exist only in memory and are cleared when the app process ends. A
permanent repository can be added later by implementing `TodoRepository`.

## Validation

Run `flutter analyze` and `flutter test` from this directory.
