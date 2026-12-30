import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../config/maps_config.dart';

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.placeId,
    required this.primaryText,
    required this.secondaryText,
  });

  final String placeId;
  final String primaryText;
  final String secondaryText;
}

class PlaceDetails {
  const PlaceDetails({
    required this.name,
    required this.address,
    required this.location,
  });

  final String name;
  final String address;
  final LatLng location;
}

class PlacesService {
  PlacesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _uuid = const Uuid();
  String? _sessionToken;

  String get _currentSessionToken => _sessionToken ??= _uuid.v4();

  void resetSessionToken() {
    _sessionToken = null;
  }

  Future<List<PlaceSuggestion>> autocomplete(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || MapsConfig.placesApiKey.isEmpty) {
      return const [];
    }

    final uri = Uri.parse('https://places.googleapis.com/v1/places:autocomplete');
    final response = await _client.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': MapsConfig.placesApiKey,
      },
      body: jsonEncode({
        'input': trimmed,
        'sessionToken': _currentSessionToken,
      }),
    );

    if (response.statusCode != 200) {
      return const [];
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final suggestions = data['suggestions'] as List<dynamic>? ?? const [];

    return suggestions
        .map((item) => (item as Map<String, dynamic>)['placePrediction'])
        .whereType<Map<String, dynamic>>()
        .map((prediction) {
          final structured =
              prediction['structuredFormat'] as Map<String, dynamic>?;
          final mainText = (structured?['mainText']
                  as Map<String, dynamic>?)?['text'] as String? ??
              (prediction['text'] as Map<String, dynamic>?)?['text']
                  as String? ??
              '';
          final secondaryText = (structured?['secondaryText']
                  as Map<String, dynamic>?)?['text'] as String? ??
              '';

          return PlaceSuggestion(
            placeId: prediction['placeId'] as String? ?? '',
            primaryText: mainText,
            secondaryText: secondaryText,
          );
        })
        .where((s) => s.placeId.isNotEmpty && s.primaryText.isNotEmpty)
        .toList();
  }

  Future<PlaceDetails?> getPlaceDetails(String placeId) async {
    if (placeId.isEmpty || MapsConfig.placesApiKey.isEmpty) {
      return null;
    }

    final uri = Uri.https(
      'places.googleapis.com',
      '/v1/places/$placeId',
      {'sessionToken': _currentSessionToken},
    );

    final response = await _client.get(
      uri,
      headers: {
        'X-Goog-Api-Key': MapsConfig.placesApiKey,
        'X-Goog-FieldMask': 'id,displayName,formattedAddress,location',
      },
    );

    // End the billing session after fetching place details.
    resetSessionToken();

    if (response.statusCode != 200) {
      return null;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final locationMap = data['location'] as Map<String, dynamic>?;
    final lat = (locationMap?['latitude'] as num?)?.toDouble();
    final lng = (locationMap?['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      return null;
    }

    final displayName =
        (data['displayName'] as Map<String, dynamic>?)?['text'] as String? ??
            '';
    final address = data['formattedAddress'] as String? ?? '';

    return PlaceDetails(
      name: displayName,
      address: address,
      location: LatLng(lat, lng),
    );
  }
}
