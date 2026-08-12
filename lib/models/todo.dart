class Todo {
  final String id;
  String title;
  String description;
  bool completed;
  String priority;
  String category;
  DateTime? dueDate;

  Todo({
    required this.id,
    required this.title,
    required this.description,
    this.completed = false,
    required this.priority,
    required this.category,
    this.dueDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'completed': completed,
      'priority': priority,
      'category': category,
      'dueDate': dueDate?.toIso8601String(),
    };
  }

  factory Todo.fromMap(Map<String, dynamic> map) {
    return Todo(
      id: map['id'],
      title: map['title'],
      description: map['description'],
      completed: map['completed'] ?? false,
      priority: map['priority'],
      category: map['category'],
      dueDate: map['dueDate'] != null
          ? DateTime.parse(map['dueDate'])
          : null,
    );
  }
}