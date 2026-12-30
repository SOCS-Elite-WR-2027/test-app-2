import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/geofence_service.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/reminder_card.dart';
import 'add_edit_reminder_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.userId = 'demo_user',
    this.userName = 'Alex',
  });

  final String userId;
  final String userName;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _editReminder(BuildContext context, Reminder reminder) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEditReminderScreen(
          userId: userId,
          reminder: reminder,
        ),
      ),
    );
  }

  Future<void> _toggleComplete(
    BuildContext context,
    ReminderService service,
    Reminder reminder,
    bool completed,
  ) async {
    try {
      final newStatus =
          completed ? ReminderStatus.completed : ReminderStatus.active;
      await service.updateStatus(
        userId: userId,
        reminderId: reminder.id,
        status: newStatus,
      );
      await GeofenceService.instance.syncForReminder(
        reminder.copyWith(status: newStatus),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update reminder: $e')),
      );
    }
  }

  Future<void> _deleteWithUndo(
    BuildContext context,
    ReminderService service,
    Reminder reminder,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await service.deleteReminder(userId: userId, reminderId: reminder.id);
      await GeofenceService.instance.removeForReminder(reminder.id);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Deleted "${reminder.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              final restored = await service.createReminder(reminder);
              await GeofenceService.instance.syncForReminder(restored);
            },
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete reminder: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reminderService = ReminderService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('RemindMeThere'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Reminder>>(
          stream: reminderService.watchReminders(userId),
          builder: (context, snapshot) {
            final reminders = snapshot.data ?? const <Reminder>[];
            final activeCount = reminders
                .where((r) => r.status == ReminderStatus.active)
                .length;
            final completedCount = reminders
                .where((r) => r.status == ReminderStatus.completed)
                .length;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        gradient: AppTheme.primaryGradient,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_greeting()},',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              userName,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Stay on top of your location-based reminders.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              label: 'Active',
                              count: activeCount,
                              icon: Icons.notifications_active_outlined,
                              accentColor: AppTheme.indigo,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SummaryCard(
                              label: 'Completed',
                              count: completedCount,
                              icon: Icons.task_alt_rounded,
                              accentColor: AppTheme.teal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Your Reminders',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (snapshot.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 36),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (snapshot.hasError)
                        AppCard(
                          child: Column(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 40,
                                color: theme.colorScheme.error,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Could not load reminders.',
                                style: theme.textTheme.bodyLarge,
                              ),
                            ],
                          ),
                        )
                      else if (reminders.isEmpty)
                        AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 36,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.location_off_outlined,
                                size: 48,
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No reminders yet',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap the + button to create your first location reminder.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: reminders.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final reminder = reminders[index];
                            return ReminderCard(
                              reminder: reminder,
                              onTap: () => _editReminder(context, reminder),
                              onToggleComplete: (completed) => _toggleComplete(
                                context,
                                reminderService,
                                reminder,
                                completed,
                              ),
                              onDelete: () => _deleteWithUndo(
                                context,
                                reminderService,
                                reminder,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.accentColor,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            '$count',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
