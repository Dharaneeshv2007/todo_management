import 'package:hive_flutter/hive_flutter.dart';
import '../models/todo.dart';

class TodoStorage {
  static const String boxName = 'todos';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(boxName);
  }

  static Box get box => Hive.box(boxName);

  static List<Todo> getTodos() {
    final data = box.values.toList();

    return data
        .map(
          (item) => Todo.fromMap(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  static Future<void> saveTodos(List<Todo> todos) async {
    await box.clear();

    for (final todo in todos) {
      await box.put(
        todo.id,
        todo.toMap(),
      );
    }
  }
}