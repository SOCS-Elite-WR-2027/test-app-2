import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../services/places_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';

class PickedLocation {
  const PickedLocation({
    required this.location,
    required this.radius,
  });

  final LatLng location;
  final double radius;
}

class PlacePickerScreen extends StatefulWidget {
  const PlacePickerScreen({
    super.key,
    this.initialLocation,
    this.initialRadius = 200,
  });

  final LatLng? initialLocation;
  final double initialRadius;

  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  static const LatLng _defaultCenter = LatLng(12.9716, 77.5946);
  static const double _minRadius = 100;
  static const double _maxRadius = 1000;

  final _searchController = TextEditingController();
  final _placesService = PlacesService();

  GoogleMapController? _mapController;
  Timer? _debounce;
  late LatLng _selectedLocation;
  late double _radius;
  String? _selectedPlaceName;
  List<PlaceSuggestion> _suggestions = const [];
  bool _isLocating = false;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation ?? _defaultCenter;
    _radius = widget.initialRadius.clamp(_minRadius, _maxRadius);
    if (widget.initialLocation == null) {
      _tryMoveToCurrentLocation();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _tryMoveToCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final target = LatLng(position.latitude, position.longitude);
      setState(() => _selectedLocation = target);
      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(target, 15.5),
      );
    } catch (_) {
      // Keep default center if current location cannot be fetched.
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = const [];
        _isSearching = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _isSearching = true);
      final results = await _placesService.autocomplete(query);
      if (!mounted) return;
      setState(() {
        _suggestions = results;
        _isSearching = false;
      });
    });
  }

  Future<void> _selectSuggestion(PlaceSuggestion suggestion) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _searchController.text = suggestion.primaryText;
      _suggestions = const [];
      _isSearching = true;
    });

    final details = await _placesService.getPlaceDetails(suggestion.placeId);
    if (!mounted) return;

    setState(() => _isSearching = false);
    if (details == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load place details.')),
      );
      return;
    }

    setState(() {
      _selectedLocation = details.location;
      _selectedPlaceName = details.name.isNotEmpty
          ? details.name
          : suggestion.primaryText;
    });

    await _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(details.location, 15.5),
    );
  }

  void _updateLocation(LatLng latLng) {
    setState(() {
      _selectedLocation = latLng;
      _selectedPlaceName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick a Place'),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _selectedLocation,
              zoom: 15,
            ),
            onMapCreated: (controller) {
              _mapController = controller;
            },
            onTap: _updateLocation,
            zoomControlsEnabled: false,
            compassEnabled: true,
            markers: {
              Marker(
                markerId: const MarkerId('selected_place'),
                position: _selectedLocation,
                draggable: true,
                onDragEnd: _updateLocation,
                infoWindow: InfoWindow(
                  title: _selectedPlaceName ?? 'Selected Location',
                ),
              ),
            },
            circles: {
              Circle(
                circleId: const CircleId('selected_radius'),
                center: _selectedLocation,
                radius: _radius,
                fillColor: AppTheme.indigo.withValues(alpha: 0.16),
                strokeColor: AppTheme.indigo,
                strokeWidth: 2,
              ),
            },
          ),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(16),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Search for a place...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                height: 18,
                                width: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : (_searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null),
                    ),
                  ),
                ),
                if (_suggestions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(16),
                      color: theme.colorScheme.surface,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: _suggestions.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _suggestions[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.location_on_outlined,
                                color: AppTheme.indigo,
                              ),
                              title: Text(
                                item.primaryText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: item.secondaryText.isNotEmpty
                                  ? Text(
                                      item.secondaryText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    )
                                  : null,
                              onTap: () => _selectSuggestion(item),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_isLocating)
            const Positioned(
              top: 76,
              left: 0,
              right: 0,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Moving to your location...'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.indigo.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: AppTheme.indigo,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedPlaceName ?? 'Selected Location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_selectedLocation.latitude.toStringAsFixed(5)}, '
                              '${_selectedLocation.longitude.toStringAsFixed(5)}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Radius',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${_radius.round()} m',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppTheme.indigo,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _radius,
                    min: _minRadius,
                    max: _maxRadius,
                    divisions: 18,
                    label: '${_radius.round()} m',
                    onChanged: (value) {
                      setState(() => _radius = value);
                    },
                  ),
                  Text(
                    'Search, tap the map, or drag the pin to adjust.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: 'Confirm Location',
                    icon: Icons.check_rounded,
                    onPressed: () {
                      Navigator.of(context).pop(
                        PickedLocation(
                          location: _selectedLocation,
                          radius: _radius,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
