import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../engine/dominant_color.dart';

/// Fotoğraftan baskın rengi bulur.
/// Fotoğraf çözme ve k-means ağır işler; arayüz donmasın diye ayrı bir
/// iş parçacığında (`compute`) çalıştırıyoruz.
class ColorService {
  Future<String> dominantColor(Uint8List bytes) => compute(_analyze, bytes);
}

String _analyze(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return '#808080';
  final oriented = img.bakeOrientation(decoded); // telefonun döndürme bilgisini uygula
  final small = img.copyResize(oriented, width: kSize, height: kSize);
  final rgb = List<int>.filled(kSize * kSize * 3, 0);
  for (var y = 0; y < kSize; y++) {
    for (var x = 0; x < kSize; x++) {
      final px = small.getPixel(x, y);
      final o = (y * kSize + x) * 3;
      rgb[o] = px.r.toInt();
      rgb[o + 1] = px.g.toInt();
      rgb[o + 2] = px.b.toInt();
    }
  }
  return dominantColorFromRgb(rgb);
}
