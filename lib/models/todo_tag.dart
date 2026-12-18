class TodoTag {
  TodoTag({required this.id, required String name}) : name = name.trim() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Tag ID cannot be empty.');
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Tag name cannot be empty.');
    }
  }

  final String id;
  final String name;

  TodoTag copyWith({String? name}) => TodoTag(id: id, name: name ?? this.name);
}
