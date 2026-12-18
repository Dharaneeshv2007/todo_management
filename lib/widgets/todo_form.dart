import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/todo_category.dart';
import '../models/task_category.dart';
import '../models/todo_input.dart';
import '../models/todo_priority.dart';
import '../models/todo_project.dart';
import '../models/todo_status.dart';
import '../models/todo_tag.dart';
import '../models/recurrence_rule.dart';
import '../models/task_reminder.dart';

class TodoForm extends StatefulWidget {
  const TodoForm({
    super.key,
    required this.onSaved,
    required this.submitLabel,
    required this.controller,
    this.initialValue,
    this.additionalContent,
  });

  final ValueChanged<TodoInput> onSaved;
  final String submitLabel;
  final TodoController controller;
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
  late final TextEditingController _durationController;
  late final TextEditingController _intervalController;
  late final TextEditingController _dayOfMonthController;
  late final TextEditingController _repetitionCountController;
  late TodoPriority _priority;
  late String _categoryId;
  String? _projectId;
  late Set<String> _selectedTagIds;
  late TodoStatus _status;
  DateTime? _startDate;
  DateTime? _dueDate;
  Duration? _startTime;
  Duration? _dueTime;
  Duration? _endTime;
  bool _isAllDay = false;
  RecurrenceFrequency? _recurrenceFrequency;
  RecurrenceIntervalUnit _intervalUnit = RecurrenceIntervalUnit.days;
  Set<int> _selectedWeekdays = {};
  DateTime? _recurrenceEndDate;
  List<TaskReminder> _reminders = [];
  int _reminderSequence = 0;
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
    final estimate = initialValue?.estimatedDuration;
    _durationController = TextEditingController(
      text: estimate == null ? '' : '${estimate.inMinutes}',
    );
    final recurrence = initialValue?.recurrenceRule;
    _intervalController = TextEditingController(
      text: '${recurrence?.interval ?? 1}',
    );
    _dayOfMonthController = TextEditingController(
      text: recurrence?.dayOfMonth?.toString() ?? '',
    );
    _repetitionCountController = TextEditingController(
      text: recurrence?.repetitionCount?.toString() ?? '',
    );
    _priority = initialValue?.priority ?? TodoPriority.medium;
    _categoryId =
        initialValue?.categoryId ?? initialValue?.category.name ?? 'general';
    _projectId = initialValue?.projectId;
    final initialTagIds = initialValue?.tagIds ?? const <String>[];
    _selectedTagIds = initialTagIds.isNotEmpty
        ? initialTagIds.toSet()
        : widget.controller.tags
              .where(
                (tag) =>
                    initialValue?.tags.any(
                      (name) => name.toLowerCase() == tag.name.toLowerCase(),
                    ) ??
                    false,
              )
              .map((tag) => tag.id)
              .toSet();
    _status = initialValue?.status ?? TodoStatus.notStarted;
    _startDate = initialValue?.startDate;
    _dueDate = initialValue?.dueDate;
    _startTime = initialValue?.startTime;
    _dueTime = initialValue?.dueTime;
    _endTime = initialValue?.endTime;
    _isAllDay = initialValue?.isAllDay ?? false;
    _recurrenceFrequency = recurrence?.frequency;
    _intervalUnit = recurrence?.intervalUnit ?? RecurrenceIntervalUnit.days;
    _selectedWeekdays = recurrence?.weekdays.toSet() ?? {};
    _recurrenceEndDate = recurrence?.endDate;
    _reminders = [...?initialValue?.reminders];
    _isImportant = initialValue?.isImportant ?? false;
    _isFavourite = initialValue?.isFavourite ?? false;
    _isPinned = initialValue?.isPinned ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _durationController.dispose();
    _intervalController.dispose();
    _dayOfMonthController.dispose();
    _repetitionCountController.dispose();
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

  Future<void> _selectDueTime() async {
    final selectedTime = _dueTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: selectedTime == null
          ? TimeOfDay.now()
          : TimeOfDay(
              hour: selectedTime.inHours,
              minute: selectedTime.inMinutes % 60,
            ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueTime = Duration(hours: picked.hour, minutes: picked.minute);
    });
  }

  Future<void> _selectRecurrenceEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recurrenceEndDate ?? _dueDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _recurrenceEndDate = picked);
    }
  }

  Future<void> _addReminder([TaskReminder? reminder]) async {
    final id = reminder?.id ?? _newReminderId();
    final edited = await showDialog<TaskReminder>(
      context: context,
      builder: (context) => _ReminderDialog(id: id, reminder: reminder),
    );
    if (edited == null || !mounted) return;
    setState(() {
      final index = _reminders.indexWhere((item) => item.id == id);
      if (index == -1) {
        _reminders.add(edited);
      } else {
        _reminders[index] = edited;
      }
    });
  }

  String _newReminderId() {
    String id;
    do {
      id =
          'reminder-${DateTime.now().microsecondsSinceEpoch}-${_reminderSequence++}';
    } while (_reminders.any((reminder) => reminder.id == id));
    return id;
  }

  RecurrenceRule? _buildRecurrenceRule() {
    final frequency = _recurrenceFrequency;
    if (frequency == null) return null;
    final interval = int.tryParse(_intervalController.text.trim()) ?? 1;
    final dayOfMonth = int.tryParse(_dayOfMonthController.text.trim());
    final repetitions = int.tryParse(_repetitionCountController.text.trim());
    return RecurrenceRule(
      frequency: frequency,
      interval: interval,
      intervalUnit: _intervalUnit,
      weekdays: _selectedWeekdays.toList(),
      dayOfMonth: frequency == RecurrenceFrequency.selectedDayOfMonth
          ? dayOfMonth
          : null,
      endDate: _recurrenceEndDate,
      repetitionCount: repetitions,
    );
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
          category: _legacyCategory(_categoryId),
          categoryId: _categoryId,
          projectId: _projectId,
          replaceProjectAssignment: true,
          startDate: _startDate,
          dueDate: _dueDate,
          startTime: _startTime,
          dueTime: _dueTime,
          endTime: _endTime,
          estimatedDuration: estimatedMinutes == null
              ? null
              : Duration(minutes: estimatedMinutes),
          isAllDay: _isAllDay,
          recurrenceRule: _buildRecurrenceRule(),
          recurrenceSeriesId: widget.initialValue?.recurrenceSeriesId,
          occurrenceIndex: widget.initialValue?.occurrenceIndex ?? 0,
          reminders: _reminders,
          notes: _notesController.text,
          tags: _selectedTags.map((tag) => tag.name).toList(),
          tagIds: _selectedTags.map((tag) => tag.id).toList(),
          replaceTags: true,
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

  TodoCategory _legacyCategory(String id) {
    for (final category in TodoCategory.values) {
      if (category.name == id) return category;
    }
    return TodoCategory.general;
  }

  List<TodoTag> get _selectedTags => widget.controller.tags
      .where((tag) => _selectedTagIds.contains(tag.id))
      .toList();

  String _dateLabel(DateTime? date) =>
      date == null ? 'Not set' : '${date.day}/${date.month}/${date.year}';

  String _frequencyLabel(RecurrenceFrequency frequency) => switch (frequency) {
    RecurrenceFrequency.daily => 'Every day',
    RecurrenceFrequency.weekdays => 'Every weekday',
    RecurrenceFrequency.weekly => 'Every week',
    RecurrenceFrequency.selectedWeekdays => 'Selected weekdays',
    RecurrenceFrequency.monthly => 'Every month',
    RecurrenceFrequency.selectedDayOfMonth => 'Selected day of month',
    RecurrenceFrequency.yearly => 'Every year',
    RecurrenceFrequency.custom => 'Custom interval',
  };

  String _weekdayLabel(int weekday) => switch (weekday) {
    DateTime.monday => 'Mon',
    DateTime.tuesday => 'Tue',
    DateTime.wednesday => 'Wed',
    DateTime.thursday => 'Thu',
    DateTime.friday => 'Fri',
    DateTime.saturday => 'Sat',
    DateTime.sunday => 'Sun',
    _ => '',
  };

  String _intervalUnitLabel(RecurrenceIntervalUnit unit) => switch (unit) {
    RecurrenceIntervalUnit.days => 'Days',
    RecurrenceIntervalUnit.weeks => 'Weeks',
    RecurrenceIntervalUnit.months => 'Months',
    RecurrenceIntervalUnit.years => 'Years',
  };

  String _reminderLabel(TaskReminder reminder) {
    if (reminder.kind == ReminderKind.atScheduledTime) {
      return 'At scheduled time';
    }
    final minutes = reminder.offset.inMinutes;
    final interval = minutes % 60 == 0
        ? '${minutes ~/ 60} hour(s)'
        : '$minutes minute(s)';
    if (reminder.kind == ReminderKind.beforeDue) {
      return '$interval before due';
    }
    final anchor = reminder.anchor == ReminderAnchor.dueDate
        ? 'due time'
        : 'scheduled time';
    return '$interval before $anchor';
  }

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
            DropdownButtonFormField<String>(
              initialValue:
                  widget.controller.categories.any(
                    (category) => category.id == _categoryId,
                  )
                  ? _categoryId
                  : 'general',
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: widget.controller.categories
                  .map(
                    (TaskCategory category) => DropdownMenuItem(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _categoryId = value);
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String?>(
              initialValue: _projectId,
              decoration: const InputDecoration(
                labelText: 'Project',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No project'),
                ),
                ...widget.controller.projects
                    .where(
                      (project) =>
                          !project.isArchived || project.id == _projectId,
                    )
                    .map(
                      (TodoProject project) => DropdownMenuItem<String?>(
                        value: project.id,
                        child: Text(project.name),
                      ),
                    ),
              ],
              onChanged: (value) => setState(() => _projectId = value),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('All-day task'),
              value: _isAllDay,
              onChanged: (value) => setState(() {
                _isAllDay = value ?? false;
                if (_isAllDay) {
                  _startTime = null;
                  _dueTime = null;
                  _endTime = null;
                }
              }),
            ),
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
                  : () => setState(() {
                      _dueDate = null;
                      _dueTime = null;
                    }),
            ),
            if (!_isAllDay) ...[
              _DateTimeTile(
                title: 'Start time',
                value: _timeLabel(_startTime),
                onSelect: () => _selectTime(start: true),
                onClear: _startTime == null
                    ? null
                    : () => setState(() => _startTime = null),
              ),
              _DateTimeTile(
                title: 'Due time',
                value: _timeLabel(_dueTime),
                onSelect: _selectDueTime,
                onClear: _dueTime == null
                    ? null
                    : () => setState(() => _dueTime = null),
              ),
              _DateTimeTile(
                title: 'End time',
                value: _timeLabel(_endTime),
                onSelect: () => _selectTime(start: false),
                onClear: _endTime == null
                    ? null
                    : () => setState(() => _endTime = null),
              ),
            ],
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
            Text('Repeat', style: Theme.of(context).textTheme.titleMedium),
            DropdownButtonFormField<RecurrenceFrequency?>(
              initialValue: _recurrenceFrequency,
              decoration: const InputDecoration(
                labelText: 'Recurrence',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Does not repeat'),
                ),
                ...RecurrenceFrequency.values.map(
                  (frequency) => DropdownMenuItem(
                    value: frequency,
                    child: Text(_frequencyLabel(frequency)),
                  ),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _recurrenceFrequency = value),
            ),
            if (_recurrenceFrequency == RecurrenceFrequency.selectedWeekdays)
              Wrap(
                spacing: 4,
                children: [
                  for (
                    var weekday = DateTime.monday;
                    weekday <= DateTime.sunday;
                    weekday++
                  )
                    FilterChip(
                      label: Text(_weekdayLabel(weekday)),
                      selected: _selectedWeekdays.contains(weekday),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _selectedWeekdays.add(weekday);
                        } else {
                          _selectedWeekdays.remove(weekday);
                        }
                      }),
                    ),
                ],
              ),
            if (_recurrenceFrequency == RecurrenceFrequency.selectedDayOfMonth)
              TextFormField(
                controller: _dayOfMonthController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Day of month (1-31)',
                ),
                validator: (value) {
                  if (_recurrenceFrequency !=
                      RecurrenceFrequency.selectedDayOfMonth) {
                    return null;
                  }
                  final day = int.tryParse(value?.trim() ?? '');
                  return day == null || day < 1 || day > 31
                      ? 'Enter a day from 1 to 31'
                      : null;
                },
              ),
            if (_recurrenceFrequency == RecurrenceFrequency.custom) ...[
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _intervalController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Every'),
                      validator: (value) {
                        if (_recurrenceFrequency !=
                            RecurrenceFrequency.custom) {
                          return null;
                        }
                        final interval = int.tryParse(value?.trim() ?? '');
                        return interval == null || interval < 1
                            ? 'Enter a positive interval'
                            : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<RecurrenceIntervalUnit>(
                      initialValue: _intervalUnit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                      items: RecurrenceIntervalUnit.values
                          .map(
                            (unit) => DropdownMenuItem(
                              value: unit,
                              child: Text(_intervalUnitLabel(unit)),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _intervalUnit = value);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
            if (_recurrenceFrequency != null) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _recurrenceEndDate == null
                      ? 'No recurrence end date'
                      : 'Repeat until ${_dateLabel(_recurrenceEndDate)}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Clear recurrence end date',
                      onPressed: _recurrenceEndDate == null
                          ? null
                          : () => setState(() => _recurrenceEndDate = null),
                      icon: const Icon(Icons.clear),
                    ),
                    IconButton(
                      tooltip: 'Set recurrence end date',
                      onPressed: _selectRecurrenceEndDate,
                      icon: const Icon(Icons.edit_calendar),
                    ),
                  ],
                ),
              ),
              TextFormField(
                controller: _repetitionCountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of repetitions (optional)',
                  helperText: 'Additional occurrences after this task',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final count = int.tryParse(value.trim());
                  return count == null || count < 0
                      ? 'Enter zero or a positive number'
                      : null;
                },
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Reminders',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _addReminder(),
                  icon: const Icon(Icons.add_alert),
                  label: const Text('Add reminder'),
                ),
              ],
            ),
            if (_reminders.isEmpty)
              const Text('No reminders configured.')
            else
              ..._reminders.map(
                (reminder) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_reminderLabel(reminder)),
                  leading: Switch(
                    value: reminder.isEnabled,
                    onChanged: (enabled) => setState(() {
                      final index = _reminders.indexWhere(
                        (item) => item.id == reminder.id,
                      );
                      _reminders[index] = reminder.copyWith(isEnabled: enabled);
                    }),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit reminder',
                        onPressed: () => _addReminder(reminder),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Delete reminder',
                        onPressed: () => setState(
                          () => _reminders.removeWhere(
                            (item) => item.id == reminder.id,
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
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
            if (widget.controller.tags.isNotEmpty) ...[
              const Text('Tags'),
              Wrap(
                spacing: 8,
                children: widget.controller.tags
                    .map(
                      (tag) => FilterChip(
                        label: Text(tag.name),
                        selected: _selectedTagIds.contains(tag.id),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _selectedTagIds.add(tag.id);
                          } else {
                            _selectedTagIds.remove(tag.id);
                          }
                        }),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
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

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.id, this.reminder});

  final String id;
  final TaskReminder? reminder;

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late final TextEditingController _minutesController;
  late ReminderKind _kind;
  late ReminderAnchor _anchor;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _kind = reminder?.kind ?? ReminderKind.beforeDue;
    _anchor = reminder?.anchor ?? ReminderAnchor.dueDate;
    _minutesController = TextEditingController(
      text: '${reminder?.offset.inMinutes ?? 15}',
    );
  }

  @override
  void dispose() {
    _minutesController.dispose();
    super.dispose();
  }

  void _save() {
    final minutes = int.tryParse(_minutesController.text.trim());
    try {
      Navigator.pop(
        context,
        TaskReminder(
          id: widget.id,
          kind: _kind,
          anchor: _kind == ReminderKind.beforeDue
              ? ReminderAnchor.dueDate
              : _kind == ReminderKind.atScheduledTime
              ? ReminderAnchor.scheduledStart
              : _anchor,
          offset: _kind == ReminderKind.atScheduledTime
              ? Duration.zero
              : Duration(minutes: minutes ?? 0),
          isEnabled: widget.reminder?.isEnabled ?? true,
        ),
      );
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.reminder == null ? 'Add reminder' : 'Edit reminder'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<ReminderKind>(
          initialValue: _kind,
          decoration: const InputDecoration(labelText: 'Reminder type'),
          items: const [
            DropdownMenuItem(
              value: ReminderKind.atScheduledTime,
              child: Text('At scheduled time'),
            ),
            DropdownMenuItem(
              value: ReminderKind.beforeDue,
              child: Text('Before due date'),
            ),
            DropdownMenuItem(
              value: ReminderKind.customInterval,
              child: Text('Custom interval'),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _kind = value;
              if (value == ReminderKind.beforeDue) {
                _anchor = ReminderAnchor.dueDate;
              } else if (value == ReminderKind.atScheduledTime) {
                _anchor = ReminderAnchor.scheduledStart;
              }
            });
          },
        ),
        if (_kind != ReminderKind.atScheduledTime)
          TextField(
            controller: _minutesController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Interval (minutes)'),
          ),
        if (_kind == ReminderKind.customInterval)
          DropdownButtonFormField<ReminderAnchor>(
            initialValue: _anchor,
            decoration: const InputDecoration(labelText: 'Before'),
            items: const [
              DropdownMenuItem(
                value: ReminderAnchor.scheduledStart,
                child: Text('Scheduled start'),
              ),
              DropdownMenuItem(
                value: ReminderAnchor.dueDate,
                child: Text('Due date'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _anchor = value);
            },
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
