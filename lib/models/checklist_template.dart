import 'subtask.dart';

class ChecklistTemplate {
  ChecklistTemplate({
    required this.id,
    required String name,
    required List<Subtask> subtasks,
  }) : name = name.trim(),
       subtasks = List.unmodifiable(subtasks) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'Checklist template ID cannot be empty.',
      );
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(
        name,
        'name',
        'Checklist template name cannot be empty.',
      );
    }
    if (this.subtasks.isEmpty) {
      throw ArgumentError.value(
        subtasks,
        'subtasks',
        'A checklist template must contain at least one subtask.',
      );
    }
  }

  final String id;
  final String name;
  final List<Subtask> subtasks;
}
