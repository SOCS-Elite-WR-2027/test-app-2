import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/geofence_service.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_field.dart';
import 'place_picker_screen.dart';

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

  LatLng? _selectedLocation;
  late ReminderTriggerType _triggerType;
  late String _category;
  late ReminderPriority _priority;
  late double _radius;
  bool _isSaving = false;
  bool _showLocationError = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.reminder;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _placeController = TextEditingController(text: existing?.placeName ?? '');
    if (existing != null) {
      _selectedLocation = LatLng(existing.latitude, existing.longitude);
    }
    _triggerType = existing?.triggerType ?? ReminderTriggerType.arrive;
    _category = existing?.category ?? 'General';
    _priority = existing?.priority ?? ReminderPriority.medium;
    _radius = (existing?.radius ?? 200).clamp(100.0, 1000.0);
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

  Future<void> _openPlacePicker() async {
    final picked = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(
        builder: (_) => PlacePickerScreen(
          initialLocation: _selectedLocation,
          initialRadius: _radius,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedLocation = picked.location;
      _radius = picked.radius;
      _showLocationError = false;
    });
  }

  Future<void> _save() async {
    final formValid = _formKey.currentState!.validate();
    final location = _selectedLocation;
    if (location == null) {
      setState(() => _showLocationError = true);
    }
    if (!formValid || location == null) return;

    setState(() => _isSaving = true);
    final now = DateTime.now();
    final existing = widget.reminder;

    final reminder = Reminder(
      id: existing?.id ?? '',
      userId: widget.userId,
      title: _titleController.text.trim(),
      notes: _notesController.text.trim(),
      placeName: _placeController.text.trim(),
      latitude: location.latitude,
      longitude: location.longitude,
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
        await GeofenceService.instance.syncForReminder(reminder);
      } else {
        final created = await _reminderService.createReminder(reminder);
        await GeofenceService.instance.syncForReminder(created);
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
    final location = _selectedLocation;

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
                          const SizedBox(height: 12),
                          AppButton(
                            label: location == null
                                ? 'Pick Location on Map'
                                : 'Change Location on Map',
                            icon: Icons.map_outlined,
                            isOutlined: true,
                            onPressed: _openPlacePicker,
                          ),
                          const SizedBox(height: 8),
                          if (location != null)
                            Row(
                              children: [
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: theme.colorScheme.secondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Selected: '
                                    '${location.latitude.toStringAsFixed(5)}, '
                                    '${location.longitude.toStringAsFixed(5)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.secondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else if (_showLocationError)
                            Text(
                              'Please pick a location on the map.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            )
                          else
                            Text(
                              'Tap the button above to choose coordinates on the map.',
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
                            min: 100,
                            max: 1000,
                            divisions: 18,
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
