import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_field.dart';

class AddEditReminderScreen extends StatefulWidget {
  const AddEditReminderScreen({
    super.key,
    required this.userId,
    this.reminder,
  });

  final String userId;
  final Reminder? reminder;

  bool get isEditing => reminder != null;

  @override
  State<AddEditReminderScreen> createState() => _AddEditReminderScreenState();
}

class _AddEditReminderScreenState extends State<AddEditReminderScreen> {
  static const double _tempLatitude = 12.9716;
  static const double _tempLongitude = 77.5946;

  static const Map<String, IconData> _categories = {
    'General': Icons.bookmark_outline_rounded,
    'Shopping': Icons.shopping_bag_outlined,
    'Work': Icons.work_outline_rounded,
    'Home': Icons.home_outlined,
    'Health': Icons.favorite_border_rounded,
    'Errands': Icons.directions_run_rounded,
  };

  final _formKey = GlobalKey<FormState>();
  final _reminderService = ReminderService();

  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late final TextEditingController _placeController;

  late ReminderTriggerType _triggerType;
  late String _category;
  late ReminderPriority _priority;
  late double _radius;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.reminder;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _placeController = TextEditingController(text: existing?.placeName ?? '');
    _triggerType = existing?.triggerType ?? ReminderTriggerType.arrive;
    _category = existing?.category ?? 'General';
    _priority = existing?.priority ?? ReminderPriority.medium;
    _radius = existing?.radius ?? 150;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  Color _priorityColor(ReminderPriority priority) {
    switch (priority) {
      case ReminderPriority.low:
        return Colors.green;
      case ReminderPriority.medium:
        return Colors.amber.shade700;
      case ReminderPriority.high:
        return Colors.redAccent;
    }
  }

  String _priorityLabel(ReminderPriority priority) {
    switch (priority) {
      case ReminderPriority.low:
        return 'Low';
      case ReminderPriority.medium:
        return 'Medium';
      case ReminderPriority.high:
        return 'High';
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final now = DateTime.now();
    final existing = widget.reminder;

    final reminder = Reminder(
      id: existing?.id ?? '',
      userId: widget.userId,
      title: _titleController.text.trim(),
      notes: _notesController.text.trim(),
      placeName: _placeController.text.trim(),
      latitude: existing?.latitude ?? _tempLatitude,
      longitude: existing?.longitude ?? _tempLongitude,
      radius: _radius,
      triggerType: _triggerType,
      category: _category,
      priority: _priority,
      status: existing?.status ?? ReminderStatus.active,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (widget.isEditing) {
        await _reminderService.updateReminder(reminder);
      } else {
        await _reminderService.createReminder(reminder);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEditing
                ? 'Reminder updated successfully.'
                : 'Reminder saved successfully.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save reminder: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Reminder' : 'Add Reminder'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppTextField(
                            controller: _titleController,
                            label: 'Title',
                            hint: 'Buy groceries',
                            prefixIcon: Icons.title_rounded,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter a reminder title.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          AppTextField(
                            controller: _notesController,
                            label: 'Notes (optional)',
                            hint: 'Milk, eggs, and bread',
                            prefixIcon: Icons.notes_rounded,
                            maxLines: 3,
                          ),
                          const SizedBox(height: 16),
                          AppTextField(
                            controller: _placeController,
                            label: 'Place name',
                            hint: 'FreshMart Supermarket',
                            prefixIcon: Icons.place_outlined,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter a place name.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Temporary coordinates: '
                            '${(widget.reminder?.latitude ?? _tempLatitude).toStringAsFixed(4)}, '
                            '${(widget.reminder?.longitude ?? _tempLongitude).toStringAsFixed(4)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trigger',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<ReminderTriggerType>(
                            segments: const [
                              ButtonSegment(
                                value: ReminderTriggerType.arrive,
                                label: Text('Arrive'),
                                icon: Icon(Icons.where_to_vote_rounded),
                              ),
                              ButtonSegment(
                                value: ReminderTriggerType.leave,
                                label: Text('Leave'),
                                icon: Icon(Icons.directions_walk_rounded),
                              ),
                            ],
                            selected: {_triggerType},
                            onSelectionChanged: (selection) {
                              setState(() => _triggerType = selection.first);
                            },
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Radius',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${_radius.round()} m',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppTheme.indigo,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: _radius,
                            min: 50,
                            max: 500,
                            divisions: 9,
                            label: '${_radius.round()} m',
                            onChanged: (value) {
                              setState(() => _radius = value);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Category',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _categories.entries.map((entry) {
                              final selected = _category == entry.key;
                              return ChoiceChip(
                                avatar: Icon(
                                  entry.value,
                                  size: 18,
                                  color: selected
                                      ? Colors.white
                                      : theme.colorScheme.primary,
                                ),
                                label: Text(entry.key),
                                selected: selected,
                                selectedColor: AppTheme.indigo,
                                labelStyle: TextStyle(
                                  color: selected ? Colors.white : null,
                                ),
                                onSelected: (_) {
                                  setState(() => _category = entry.key);
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Priority',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: ReminderPriority.values.map((priority) {
                              final selected = _priority == priority;
                              final color = _priorityColor(priority);
                              return ChoiceChip(
                                avatar: Icon(
                                  Icons.flag_rounded,
                                  size: 18,
                                  color: selected ? Colors.white : color,
                                ),
                                label: Text(_priorityLabel(priority)),
                                selected: selected,
                                selectedColor: color,
                                labelStyle: TextStyle(
                                  color: selected ? Colors.white : null,
                                ),
                                onSelected: (_) {
                                  setState(() => _priority = priority);
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: widget.isEditing
                          ? 'Update Reminder'
                          : 'Save Reminder',
                      icon: Icons.check_rounded,
                      isLoading: _isSaving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
