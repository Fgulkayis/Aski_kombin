// Renk uyumu hesabı (ml/rule_engine/color_harmony.py ile aynı mantık).
//
// Fikir: İki rengin uyumunu renk çemberindeki (HSL: ton / doygunluk / parlaklık)
// konumlarına bakarak 0 ile 1 arasında puanlarız. Bu dosya saf Dart'tır
// (Flutter'a bağlı değil), bu yüzden `flutter test` ile hızlıca test edilir.
import 'dart:math' as math;

class Hsl {
  const Hsl(this.h, this.s, this.l);
  final double h; // ton: 0-360
  final double s; // doygunluk: 0-1
  final double l; // parlaklık: 0-1
}

/// "#RRGGBB" -> [r, g, b] (0-255)
List<int> hexToRgb(String hex) {
  final h = hex.replaceFirst('#', '');
  return [
    int.parse(h.substring(0, 2), radix: 16),
    int.parse(h.substring(2, 4), radix: 16),
    int.parse(h.substring(4, 6), radix: 16),
  ];
}

String rgbToHex(int r, int g, int b) {
  String two(int v) => v.clamp(0, 255).toRadixString(16).padLeft(2, '0').toUpperCase();
  return '#${two(r)}${two(g)}${two(b)}';
}

Hsl rgbToHsl(int r, int g, int b) {
  final rr = r / 255.0, gg = g / 255.0, bb = b / 255.0;
  final mx = math.max(rr, math.max(gg, bb));
  final mn = math.min(rr, math.min(gg, bb));
  final l = (mx + mn) / 2.0;
  final d = mx - mn;
  if (d == 0) return Hsl(0, 0, l);
  final s = d / (1.0 - (2.0 * l - 1.0).abs());
  double h;
  if (mx == rr) {
    h = ((gg - bb) / d) % 6.0; // Dart'ta % negatif sayıda da 0-6 arası verir
  } else if (mx == gg) {
    h = (bb - rr) / d + 2.0;
  } else {
    h = (rr - gg) / d + 4.0;
  }
  return Hsl(h * 60.0, s, l);
}

Hsl hexToHsl(String hex) {
  final c = hexToRgb(hex);
  return rgbToHsl(c[0], c[1], c[2]);
}

bool _isNavy(Hsl c) => c.h >= 205 && c.h <= 255 && c.l < 0.30;
bool _isDenim(Hsl c) => c.h >= 200 && c.h <= 225 && c.s <= 0.50 && c.l >= 0.30 && c.l <= 0.65;
bool _isTan(Hsl c) => c.h >= 20 && c.h <= 50 && c.s <= 0.60 && c.l >= 0.35;
bool _isOlive(Hsl c) => c.h >= 60 && c.h <= 90 && c.s <= 0.40 && c.l <= 0.55;

/// Renk "nötr" mü? (her renkle uyumlu sayılan renkler)
bool isNeutral(Hsl c) {
  if (c.s < 0.15) return true; // gri tonları, siyah, beyaz
  if (c.l < 0.15 || c.l > 0.90) return true; // çok koyu / çok açık
  return _isNavy(c) || _isDenim(c) || _isTan(c) || _isOlive(c);
}

/// Renk çemberinde iki ton arasındaki en kısa açı farkı (0-180).
double hueDistance(double h1, double h2) {
  final d = (h1 - h2).abs();
  return math.min(d, 360.0 - d);
}

/// İki rengin uyum puanı (0-1).
double pairScore(String hexA, String hexB) {
  final a = hexToHsl(hexA), b = hexToHsl(hexB);
  final na = isNeutral(a), nb = isNeutral(b);
  if (na && nb) return 0.85; // iki nötr: dengeli
  if (na || nb) return 0.90; // nötr + canlı: güvenli ve şık
  final d = hueDistance(a.h, b.h);
  if (d <= 15) return 0.90; // aynı ton (monokrom)
  if (d <= 45) return 0.80; // yan yana tonlar (analog)
  if (d <= 75) return 0.50;
  if (d < 150) return 0.40; // dağınık
  return 0.65; // karşıt tonlar (tamamlayıcı)
}

int vividCount(List<String> hexes) =>
    hexes.where((h) => !isNeutral(hexToHsl(h))).length;

/// Kombindeki tüm renk çiftlerinin ortalaması; üçten fazla canlı renk cezalıdır.
double comboColorScore(List<String> hexes) {
  final n = hexes.length;
  if (n < 2) return 1.0;
  double sum = 0;
  int count = 0;
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      sum += pairScore(hexes[i], hexes[j]);
      count++;
    }
  }
  var avg = sum / count;
  if (vividCount(hexes) > 3) avg *= 0.6;
  return avg;
}

/// Rengin yaklaşık Türkçe adı (açıklama cümleleri için).
String colorNameTr(String hex) {
  final c = hexToHsl(hex);
  if (c.l > 0.90) return 'beyaz';
  if (c.s < 0.15) {
    if (c.l < 0.22) return 'siyah';
    if (c.l > 0.85) return 'beyaz';
    return 'gri';
  }
  if (c.l < 0.15) return 'siyah';
  if (_isNavy(c)) return 'lacivert';
  if (_isDenim(c)) return 'kot mavisi';
  if (_isTan(c)) return c.l >= 0.65 ? 'bej' : 'kahverengi';
  if (_isOlive(c)) return 'haki';
  if (c.h < 15 || c.h >= 345) return c.l < 0.30 ? 'bordo' : 'kırmızı';
  if (c.h < 40) return 'turuncu';
  if (c.h < 70) return 'sarı';
  if (c.h < 165) return 'yeşil';
  if (c.h < 200) return 'turkuaz';
  if (c.h < 250) return 'mavi';
  if (c.h < 290) return 'mor';
  return 'pembe';
}
