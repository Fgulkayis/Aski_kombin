import 'dart:convert';

import 'package:http/http.dart' as http;

class City {
  const City(this.name, this.lat, this.lon);
  final String name;
  final double lat;
  final double lon;
}

/// Açılır listede gösterilen şehirler (istersen yenilerini ekleyebilirsin).
const List<City> kCities = [
  City('İstanbul', 41.01, 28.98),
  City('Ankara', 39.93, 32.86),
  City('İzmir', 38.42, 27.14),
  City('Bursa', 40.19, 29.06),
  City('Antalya', 36.90, 30.69),
  City('Trabzon', 41.00, 39.72),
  City('Erzurum', 39.90, 41.27),
  City('Konya', 37.87, 32.48),
  City('Gaziantep', 37.07, 37.38),
  City('Samsun', 41.29, 36.33),
];

class WeatherInfo {
  const WeatherInfo({required this.temperature, required this.precipitation});
  final double temperature; // °C
  final double precipitation; // mm
  bool get isRainy => precipitation > 0.1;
}

/// Open-Meteo: ücretsiz, anahtar (API key) gerektirmeyen hava durumu servisi.
class WeatherService {
  /// Başarısız olursa (internet yok vb.) null döner; uygulama manuel sıcaklık seçimine geçer.
  Future<WeatherInfo?> fetch(City city) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': city.lat.toString(),
      'longitude': city.lon.toString(),
      'current': 'temperature_2m,precipitation',
    });
    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final cur = (jsonDecode(res.body) as Map<String, dynamic>)['current'] as Map<String, dynamic>;
      return WeatherInfo(
        temperature: (cur['temperature_2m'] as num).toDouble(),
        precipitation: (cur['precipitation'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}
