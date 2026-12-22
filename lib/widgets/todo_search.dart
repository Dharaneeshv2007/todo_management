import 'package:flutter/material.dart';

class TodoSearch extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final List<String> recentSearches;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onSelectRecent;
  final VoidCallback? onClearHistory;

  const TodoSearch({
    super.key,
    required this.controller,
    required this.onChanged,
    this.recentSearches = const [],
    this.onSubmitted,
    this.onSelectRecent,
    this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            decoration: InputDecoration(
              hintText: 'Search tasks, tags, projects, priority, status, date...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: controller.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (recentSearches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Icon(Icons.history, size: 18),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      children: recentSearches
                          .map(
                            (search) => ActionChip(
                              label: Text(search),
                              onPressed: () => onSelectRecent?.call(search),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Clear search history',
                    onPressed: onClearHistory,
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
