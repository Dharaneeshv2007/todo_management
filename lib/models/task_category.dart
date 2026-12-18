class TaskCategory {
  const TaskCategory({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.iconCodePoint,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final int colorValue;
  final int iconCodePoint;
  final bool isBuiltIn;

  static const List<TaskCategory> predefined = [
    TaskCategory(
      id: 'personal',
      name: 'Personal',
      colorValue: 0xFF6750A4,
      iconCodePoint: 0xe7fd,
      isBuiltIn: true,
    ),
    TaskCategory(
      id: 'work',
      name: 'Work',
      colorValue: 0xFF006A60,
      iconCodePoint: 0xe8f9,
      isBuiltIn: true,
    ),
    TaskCategory(
      id: 'college',
      name: 'College',
      colorValue: 0xFF386A20,
      iconCodePoint: 0xe80c,
      isBuiltIn: true,
    ),
    TaskCategory(
      id: 'health',
      name: 'Health',
      colorValue: 0xFFBA1A1A,
      iconCodePoint: 0xe3f3,
      isBuiltIn: true,
    ),
    TaskCategory(
      id: 'shopping',
      name: 'Shopping',
      colorValue: 0xFF7D5260,
      iconCodePoint: 0xe59c,
      isBuiltIn: true,
    ),
    TaskCategory(
      id: 'general',
      name: 'General',
      colorValue: 0xFF625B71,
      iconCodePoint: 0xe88a,
      isBuiltIn: true,
    ),
  ];

  TaskCategory copyWith({String? name, int? colorValue, int? iconCodePoint}) {
    return TaskCategory(
      id: id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      isBuiltIn: isBuiltIn,
    );
  }
}
