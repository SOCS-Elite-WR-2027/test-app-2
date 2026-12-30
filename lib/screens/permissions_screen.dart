import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/app_permission_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  final _permissionService = AppPermissionService();
  AppPermissionSnapshot? _snapshot;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final snapshot = await _permissionService.checkAll();
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
  }

  Future<void> _runAction(Future<PermissionStatus> Function() action) async {
    setState(() => _isBusy = true);
    final status = await action();
    await _refresh();
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (status.isPermanentlyDenied) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Permission is disabled. Open app settings to enable it.',
          ),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: _permissionService.openSettings,
          ),
        ),
      );
    }
  }

  String _statusLabel(PermissionStatus status) {
    if (status.isGranted) return 'Granted';
    if (status.isPermanentlyDenied) return 'Denied (Settings)';
    if (status.isRestricted) return 'Restricted';
    return 'Not Granted';
  }

  Color _statusColor(PermissionStatus status) {
    if (status.isGranted) return AppTheme.teal;
    if (status.isPermanentlyDenied || status.isRestricted) {
      return Colors.redAccent;
    }
    return Colors.amber.shade800;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snapshot = _snapshot;

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: snapshot == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppCard(
                          gradient: AppTheme.primaryGradient,
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.shield_outlined,
                                color: Colors.white,
                                size: 32,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Why these permissions matter',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Android requires asking for foreground location '
                                'first, then background location separately. '
                                'You can still use the app even if you decline.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _PermissionCard(
                          icon: Icons.notifications_active_outlined,
                          title: 'Notifications',
                          description:
                              'Needed to alert you the moment you arrive at or '
                              'leave a saved reminder place.',
                          statusLabel: _statusLabel(snapshot.notifications),
                          statusColor: _statusColor(snapshot.notifications),
                          buttonLabel: snapshot.notifications.isGranted
                              ? null
                              : (snapshot.notifications.isPermanentlyDenied
                                  ? 'Open App Settings'
                                  : 'Allow Notifications'),
                          onPressed: _isBusy || snapshot.notifications.isGranted
                              ? null
                              : () {
                                  if (snapshot
                                      .notifications.isPermanentlyDenied) {
                                    _permissionService.openSettings();
                                  } else {
                                    _runAction(
                                      _permissionService.requestNotifications,
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 14),
                        _PermissionCard(
                          icon: Icons.my_location_rounded,
                          title: '1. Foreground Location',
                          description:
                              'Allows RemindMeThere to show your position on '
                              'the map while you use the app.',
                          statusLabel:
                              _statusLabel(snapshot.foregroundLocation),
                          statusColor:
                              _statusColor(snapshot.foregroundLocation),
                          buttonLabel: snapshot.foregroundLocation.isGranted
                              ? null
                              : (snapshot
                                      .foregroundLocation.isPermanentlyDenied
                                  ? 'Open App Settings'
                                  : 'Allow While Using App'),
                          onPressed: _isBusy ||
                                  snapshot.foregroundLocation.isGranted
                              ? null
                              : () {
                                  if (snapshot.foregroundLocation
                                      .isPermanentlyDenied) {
                                    _permissionService.openSettings();
                                  } else {
                                    _runAction(
                                      _permissionService
                                          .requestForegroundLocation,
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 14),
                        _PermissionCard(
                          icon: Icons.location_searching_rounded,
                          title: '2. Background Location',
                          description: snapshot.foregroundLocation.isGranted
                              ? 'Lets RemindMeThere trigger arrive and leave '
                                  'reminders even when the app is closed.'
                              : 'Grant Foreground Location first, then enable '
                                  'background location separately.',
                          statusLabel:
                              _statusLabel(snapshot.backgroundLocation),
                          statusColor:
                              _statusColor(snapshot.backgroundLocation),
                          buttonLabel: snapshot.backgroundLocation.isGranted
                              ? null
                              : (!snapshot.foregroundLocation.isGranted
                                  ? 'Grant Foreground First'
                                  : (snapshot.backgroundLocation
                                          .isPermanentlyDenied
                                      ? 'Open App Settings'
                                      : 'Allow All the Time')),
                          onPressed: _isBusy ||
                                  snapshot.backgroundLocation.isGranted ||
                                  !snapshot.foregroundLocation.isGranted
                              ? null
                              : () {
                                  if (snapshot.backgroundLocation
                                      .isPermanentlyDenied) {
                                    _permissionService.openSettings();
                                  } else {
                                    _runAction(
                                      _permissionService
                                          .requestBackgroundLocation,
                                    );
                                  }
                                },
                        ),
                        const SizedBox(height: 20),
                        AppButton(
                          label: 'Open App Settings',
                          icon: Icons.settings_outlined,
                          isOutlined: true,
                          onPressed: _permissionService.openSettings,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.statusColor,
    this.buttonLabel,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final String description;
  final String statusLabel;
  final Color statusColor;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: statusColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (buttonLabel != null) ...[
            const SizedBox(height: 14),
            AppButton(
              label: buttonLabel!,
              onPressed: onPressed,
            ),
          ],
        ],
      ),
    );
  }
}
