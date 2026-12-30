import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../models/reminder.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import 'add_edit_reminder_screen.dart';

enum _LocationState {
  loading,
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.userId = 'demo_user',
  });

  final String userId;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const CameraPosition _fallbackPosition = CameraPosition(
    target: LatLng(12.9716, 77.5946),
    zoom: 14,
  );

  final _reminderService = ReminderService();
  GoogleMapController? _mapController;
  Position? _currentPosition;
  _LocationState _locationState = _LocationState.loading;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _mapController?.dispose();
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

  double _priorityHue(ReminderPriority priority) {
    switch (priority) {
      case ReminderPriority.low:
        return BitmapDescriptor.hueGreen;
      case ReminderPriority.medium:
        return BitmapDescriptor.hueOrange;
      case ReminderPriority.high:
        return BitmapDescriptor.hueRed;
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

  Future<void> _initLocation({bool requestPermission = true}) async {
    setState(() => _locationState = _LocationState.loading);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() => _locationState = _LocationState.serviceDisabled);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        setState(() => _locationState = _LocationState.permissionDenied);
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() => _locationState = _LocationState.permissionDeniedForever);
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;

      setState(() {
        _currentPosition = position;
        _locationState = _LocationState.ready;
      });
      await _moveCameraToCurrentLocation();
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationState = _LocationState.error);
    }
  }

  Future<void> _moveCameraToCurrentLocation() async {
    final controller = _mapController;
    final position = _currentPosition;
    if (controller == null || position == null) return;

    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 15.5,
        ),
      ),
    );
  }

  Future<void> _onReturnToLocationPressed() async {
    if (_locationState != _LocationState.ready) {
      await _initLocation();
      return;
    }

    try {
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() => _currentPosition = position);
      await _moveCameraToCurrentLocation();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to fetch current location.')),
      );
    }
  }

  void _showReminderDetails(Reminder reminder) {
    final theme = Theme.of(context);
    final color = _priorityColor(reminder.priority);
    final isArrive = reminder.triggerType == ReminderTriggerType.arrive;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.place_rounded, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reminder.title,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            reminder.placeName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (reminder.notes.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    reminder.notes,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      avatar: Icon(
                        isArrive
                            ? Icons.where_to_vote_rounded
                            : Icons.directions_walk_rounded,
                        size: 16,
                        color: isArrive ? AppTheme.indigo : AppTheme.teal,
                      ),
                      label: Text(isArrive ? 'On Arrive' : 'On Leave'),
                    ),
                    Chip(
                      avatar: Icon(Icons.flag_rounded, size: 16, color: color),
                      label: Text(_priorityLabel(reminder.priority)),
                    ),
                    Chip(
                      avatar: const Icon(Icons.radar_rounded, size: 16),
                      label: Text('${reminder.radius.round()} m'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.bookmark_outline_rounded, size: 16),
                      label: Text(reminder.category),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Edit Reminder',
                  icon: Icons.edit_rounded,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AddEditReminderScreen(
                          userId: widget.userId,
                          reminder: reminder,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusCard(BuildContext context) {
    final theme = Theme.of(context);

    String title;
    String message;
    String buttonLabel;
    IconData icon;
    VoidCallback onPressed;

    switch (_locationState) {
      case _LocationState.serviceDisabled:
        title = 'Location is turned off';
        message =
            'Turn on GPS/location services so RemindMeThere can show your position on the map.';
        buttonLabel = 'Open Location Settings';
        icon = Icons.location_off_rounded;
        onPressed = () async {
          await Geolocator.openLocationSettings();
          if (mounted) _initLocation(requestPermission: false);
        };
      case _LocationState.permissionDenied:
        title = 'Location permission needed';
        message =
            'Allow location access to view your current position and trigger nearby reminders.';
        buttonLabel = 'Allow Location';
        icon = Icons.my_location_outlined;
        onPressed = _initLocation;
      case _LocationState.permissionDeniedForever:
        title = 'Permission permanently denied';
        message =
            'Location permission is disabled for RemindMeThere. Enable it in app settings to continue.';
        buttonLabel = 'Open App Settings';
        icon = Icons.settings_outlined;
        onPressed = () async {
          await Geolocator.openAppSettings();
          if (mounted) _initLocation(requestPermission: false);
        };
      case _LocationState.error:
        title = 'Could not get location';
        message =
            'Something went wrong while fetching your location. Please try again.';
        buttonLabel = 'Retry';
        icon = Icons.error_outline_rounded;
        onPressed = _initLocation;
      case _LocationState.loading:
      case _LocationState.ready:
        return const SizedBox.shrink();
    }

    return Positioned(
      left: 16,
      right: 16,
      bottom: 88,
      child: AppCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: theme.colorScheme.primary),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: buttonLabel,
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initialPosition = _currentPosition != null
        ? CameraPosition(
            target: LatLng(
              _currentPosition!.latitude,
              _currentPosition!.longitude,
            ),
            zoom: 15.5,
          )
        : _fallbackPosition;

    return Scaffold(
      appBar: AppBar(title: const Text('Map')),
      body: StreamBuilder<List<Reminder>>(
        stream: _reminderService.watchReminders(widget.userId),
        builder: (context, snapshot) {
          final activeReminders = (snapshot.data ?? const <Reminder>[])
              .where((r) => r.status == ReminderStatus.active)
              .toList();

          final markers = activeReminders.map((reminder) {
            return Marker(
              markerId: MarkerId(reminder.id),
              position: LatLng(reminder.latitude, reminder.longitude),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                _priorityHue(reminder.priority),
              ),
              onTap: () => _showReminderDetails(reminder),
            );
          }).toSet();

          final circles = activeReminders.map((reminder) {
            final color = _priorityColor(reminder.priority);
            return Circle(
              circleId: CircleId('circle_${reminder.id}'),
              center: LatLng(reminder.latitude, reminder.longitude),
              radius: reminder.radius,
              fillColor: color.withValues(alpha: 0.16),
              strokeColor: color,
              strokeWidth: 2,
            );
          }).toSet();

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: initialPosition,
                onMapCreated: (controller) {
                  _mapController = controller;
                  if (_currentPosition != null) {
                    _moveCameraToCurrentLocation();
                  }
                },
                myLocationEnabled: _locationState == _LocationState.ready,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                compassEnabled: true,
                markers: markers,
                circles: circles,
              ),
              if (_locationState == _LocationState.loading)
                const Positioned(
                  top: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text('Finding your location...'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              _buildStatusCard(context),
              Positioned(
                right: 16,
                bottom: 20,
                child: FloatingActionButton.small(
                  heroTag: 'return_to_location_fab',
                  backgroundColor: AppTheme.teal,
                  foregroundColor: Colors.white,
                  tooltip: 'My location',
                  onPressed: _onReturnToLocationPressed,
                  child: const Icon(Icons.my_location_rounded),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
