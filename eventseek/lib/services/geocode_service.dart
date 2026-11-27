import 'dart:convert';
import 'dart:io';

class GeocodeResult {
  final String formattedAddress;
  final String? road;
  final String? houseNumber;
  final String? colonia;
  final String? city;

  const GeocodeResult({
    required this.formattedAddress,
    this.road,
    this.houseNumber,
    this.colonia,
    this.city,
  });
}

class GeocodeService {
  /// Realiza geocodificación inversa a partir de latitud y longitud.
  /// Identifica automáticamente calle, número exterior, colonia y ciudad.
  static Future<GeocodeResult?> reverseGeocode(double lat, double lng) async {
    HttpClient? client;
    try {
      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);

      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&addressdetails=1&accept-language=es',
      );

      final request = await client.getUrl(uri);
      request.headers.set('User-Agent', 'EventSeekApp/1.0 (contact: eventseek.mobile@gmail.com)');
      request.headers.set('Accept', 'application/json');

      final response = await request.close().timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>?;

        if (address != null) {
          final road = (address['road'] ?? address['pedestrian'] ?? address['street'])?.toString();
          final houseNumber = (address['house_number'])?.toString();
          final colonia = (address['neighbourhood'] ??
                  address['suburb'] ??
                  address['residential'] ??
                  address['quarter'] ??
                  address['city_district'])
              ?.toString();
          final city = (address['city'] ??
                  address['town'] ??
                  address['municipality'] ??
                  address['county'] ??
                  address['state'])
              ?.toString();

          final parts = <String>[];
          if (road != null && road.isNotEmpty) {
            if (houseNumber != null && houseNumber.isNotEmpty) {
              parts.add('$road #$houseNumber');
            } else {
              parts.add(road);
            }
          }
          if (colonia != null && colonia.isNotEmpty) {
            parts.add('Col. $colonia');
          }
          if (city != null && city.isNotEmpty) {
            parts.add(city);
          }

          if (parts.isNotEmpty) {
            return GeocodeResult(
              formattedAddress: parts.join(', '),
              road: road,
              houseNumber: houseNumber,
              colonia: colonia,
              city: city,
            );
          }
        }

        final displayName = data['display_name']?.toString();
        if (displayName != null && displayName.isNotEmpty) {
          final pieces = displayName.split(',').map((s) => s.trim()).toList();
          final formatted = pieces.take(3).join(', ');
          return GeocodeResult(formattedAddress: formatted);
        }
      }
    } catch (_) {
      // En caso de error de red o timeout, retorna null sin interrumpir la app
    } finally {
      client?.close();
    }
    return null;
  }
}
