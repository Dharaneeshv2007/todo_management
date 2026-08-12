import 'package:flutter/material.dart';

class TodoSort extends StatelessWidget {
  final String selectedSort;
  final ValueChanged<String> onSortChanged;

  const TodoSort({
    super.key,
    required this.selectedSort,
    required this.onSortChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 4,
      ),
      child: Row(
        children: [
          const Icon(Icons.sort),
          const SizedBox(width: 8),
          const Text(
            'Sort:',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: selectedSort,
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Default',
                  child: Text('Default'),
                ),
                DropdownMenuItem(
                  value: 'Priority: High → Low',
                  child: Text('Priority: High → Low'),
                ),
                DropdownMenuItem(
                  value: 'Priority: Low → High',
                  child: Text('Priority: Low → High'),
                ),
                DropdownMenuItem(
                  value: 'Due Date: Earliest',
                  child: Text('Due Date: Earliest'),
                ),
                DropdownMenuItem(
                  value: 'Due Date: Latest',
                  child: Text('Due Date: Latest'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onSortChanged(value);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}