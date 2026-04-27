import 'dart:convert';
import 'package:http/http.dart' as http;

/// API service to communicate with the Open FoodLoop backend.
class ApiService {
  // For Android emulator use 10.0.2.2; for physical device use your machine's IP.
  static const String baseUrl = 'http://10.0.2.2:8000/api';

  /// POST /api/ngo/location — Send the NGO van's live GPS coordinates.
  static Future<Map<String, dynamic>> updateLocation({
    required String ngoId,
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.parse('$baseUrl/ngo/location');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'ngo_id': ngoId,
        'lat': lat,
        'lng': lng,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception(
        'Failed to update location: ${response.statusCode} — ${response.body}',
      );
    }
  }

  /// GET /api/health — Check backend connectivity.
  static Future<bool> checkHealth() async {
    try {
      final uri = Uri.parse('$baseUrl/health');
      final response = await http.get(uri).timeout(
        const Duration(seconds: 5),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
