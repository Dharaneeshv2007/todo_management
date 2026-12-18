import 'package:flutter/material.dart';

import '../models/todo_category.dart';
import '../models/todo_input.dart';
import '../models/todo_priority.dart';
import '../models/todo_status.dart';

class TodoForm extends StatefulWidget {
  const TodoForm({
    super.key,
    required this.onSaved,
    required this.submitLabel,
    this.initialValue,
    this.additionalContent,
  });

  final ValueChanged<TodoInput> onSaved;
  final String submitLabel;
  final TodoInput? initialValue;
  final Widget? additionalContent;

  @override
  State<TodoForm> createState() => _TodoFormState();
}

class _TodoFormState extends State<TodoForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _notesController;
  late final TextEditingController _tagsController;
  late final TextEditingController _durationController;
  late TodoPriority _priority;
  late TodoCategory _category;
  late TodoStatus _status;
  DateTime? _startDate;
  DateTime? _dueDate;
  Duration? _startTime;
  Duration? _endTime;
  bool _isImportant = false;
  bool _isFavourite = false;
  bool _isPinned = false;

  @override
  void initState() {
    super.initState();
    final initialValue = widget.initialValue;
    _titleController = TextEditingController(text: initialValue?.title);
    _descriptionController = TextEditingController(
      text: initialValue?.description,
    );
    _notesController = TextEditingController(text: initialValue?.notes);
    _tagsController = TextEditingController(
      text: initialValue?.tags.join(', '),
    );
    final estimate = initialValue?.estimatedDuration;
    _durationController = TextEditingController(
      text: estimate == null ? '' : '${estimate.inMinutes}',
    );
    _priority = initialValue?.priority ?? TodoPriority.medium;
    _category = initialValue?.category ?? TodoCategory.general;
    _status = initialValue?.status ?? TodoStatus.notStarted;
    _startDate = initialValue?.startDate;
    _dueDate = initialValue?.dueDate;
    _startTime = initialValue?.startTime;
    _endTime = initialValue?.endTime;
    _isImportant = initialValue?.isImportant ?? false;
    _isFavourite = initialValue?.isFavourite ?? false;
    _isPinned = initialValue?.isPinned ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _tagsController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _selectDate({required bool start}) async {
    final selectedDate = start ? _startDate : _dueDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      if (start) {
        _startDate = picked;
      } else {
        _dueDate = picked;
      }
    });
  }

  Future<void> _selectTime({required bool start}) async {
    final selectedTime = start ? _startTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: selectedTime == null
          ? TimeOfDay.now()
          : TimeOfDay(
              hour: selectedTime.inHours,
              minute: selectedTime.inMinutes % 60,
            ),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      final duration = Duration(hours: picked.hour, minutes: picked.minute);
      if (start) {
        _startTime = duration;
      } else {
        _endTime = duration;
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final estimatedMinutes = int.tryParse(_durationController.text.trim());
    try {
      widget.onSaved(
        TodoInput(
          title: _titleController.text,
          description: _descriptionController.text,
          status: _status,
          priority: _priority,
          category: _category,
          startDate: _startDate,
          dueDate: _dueDate,
          startTime: _startTime,
          endTime: _endTime,
          estimatedDuration: estimatedMinutes == null
              ? null
              : Duration(minutes: estimatedMinutes),
          notes: _notesController.text,
          tags: _tagsController.text.split(','),
          isImportant: _isImportant,
          isFavourite: _isFavourite,
          isPinned: _isPinned,
        ),
      );
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message?.toString() ?? 'Invalid task.')),
      );
    }
  }

  String _dateLabel(DateTime? date) =>
      date == null ? 'Not set' : '${date.day}/${date.month}/${date.year}';

  String _timeLabel(Duration? time) {
    if (time == null) {
      return 'Not set';
    }
    final hour = time.inHours;
    final minute = time.inMinutes % 60;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: ListView(
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Task title',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Please enter a title'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Detailed description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<TodoPriority>(
              initialValue: _priority,
              decoration: const InputDecoration(
                labelText: 'Priority',
                border: OutlineInputBorder(),
              ),
              items: TodoPriority.values
                  .map(
                    (priority) => DropdownMenuItem(
                      value: priority,
                      child: Text(priority.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _priority = value);
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<TodoStatus>(
              initialValue: _status,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: TodoStatus.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _status = value);
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<TodoCategory>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: TodoCategory.values
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _category = value);
                }
              },
            ),
            const SizedBox(height: 8),
            _DateTimeTile(
              title: 'Start date',
              value: _dateLabel(_startDate),
              onSelect: () => _selectDate(start: true),
              onClear: _startDate == null
                  ? null
                  : () => setState(() => _startDate = null),
            ),
            _DateTimeTile(
              title: 'Due date',
              value: _dateLabel(_dueDate),
              onSelect: () => _selectDate(start: false),
              onClear: _dueDate == null
                  ? null
                  : () => setState(() => _dueDate = null),
            ),
            _DateTimeTile(
              title: 'Start time',
              value: _timeLabel(_startTime),
              onSelect: () => _selectTime(start: true),
              onClear: _startTime == null
                  ? null
                  : () => setState(() => _startTime = null),
            ),
            _DateTimeTile(
              title: 'End time',
              value: _timeLabel(_endTime),
              onSelect: () => _selectTime(start: false),
              onClear: _endTime == null
                  ? null
                  : () => setState(() => _endTime = null),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Estimated duration (minutes)',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return null;
                }
                final minutes = int.tryParse(value.trim());
                return minutes == null || minutes <= 0
                    ? 'Enter a positive number of minutes'
                    : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _tagsController,
              decoration: const InputDecoration(
                labelText: 'Tags',
                hintText: 'Separate tags with commas',
                border: OutlineInputBorder(),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Important'),
              value: _isImportant,
              onChanged: (value) => setState(() {
                _isImportant = value ?? false;
                if (!_isImportant) {
                  _isPinned = false;
                }
              }),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Favourite'),
              value: _isFavourite,
              onChanged: (value) =>
                  setState(() => _isFavourite = value ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pin task'),
              value: _isPinned,
              onChanged: (value) => setState(() {
                _isPinned = value ?? false;
                if (_isPinned) {
                  _isImportant = true;
                }
              }),
            ),
            if (widget.additionalContent != null) ...[
              const SizedBox(height: 8),
              widget.additionalContent!,
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _save,
                child: Text(widget.submitLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTimeTile extends StatelessWidget {
  const _DateTimeTile({
    required this.title,
    required this.value,
    required this.onSelect,
    required this.onClear,
  });

  final String title;
  final String value;
  final VoidCallback onSelect;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(value),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onClear != null)
            IconButton(
              tooltip: 'Clear $title',
              icon: const Icon(Icons.clear),
              onPressed: onClear,
            ),
          IconButton(
            tooltip: 'Set $title',
            icon: const Icon(Icons.edit_calendar),
            onPressed: onSelect,
          ),
        ],
      ),
    );
  }
}
