// Kıyafetin baskın rengini bulma (ml/rule_engine/dominant_color.py ile aynı adımlar).
//
// Adımlar:
//   1) Görüntü 64x64'e küçültülmüş piksel listesi olarak gelir
//   2) Kenar şeritlerinden "arka plan rengi" tahmin edilir
//   3) Ortadaki bölgeden arka plana yakın pikseller atılır
//   4) Kalan piksellere k-means (k=3) uygulanır; en kalabalık kümenin rengi alınır
//
// Saf Dart: Flutter'a bağlı değil, bu yüzden test edilebilir.
import 'color_harmony.dart';

const int kSize = 64;
const int kClusters = 3;
const int kIterations = 12;
const double kBgDistance = 40.0;

/// [rgb]: kSize*kSize*3 uzunlukta, satır satır [r,g,b,r,g,b,...] değerleri.
String dominantColorFromRgb(List<int> rgb, {int size = kSize, int k = kClusters, int iters = kIterations}) {
  List<double> px(int x, int y) {
    final o = (y * size + x) * 3;
    return [rgb[o].toDouble(), rgb[o + 1].toDouble(), rgb[o + 2].toDouble()];
  }

  // 2) Arka plan rengi: kenar şeritlerinin ortalaması
  final m = (size * 0.08).round();
  var bgR = 0.0, bgG = 0.0, bgB = 0.0;
  var bgN = 0;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final onBorder = y < m || y >= size - m || x < m || x >= size - m;
      if (!onBorder) continue;
      final p = px(x, y);
      bgR += p[0];
      bgG += p[1];
      bgB += p[2];
      bgN++;
    }
  }
  bgR /= bgN;
  bgG /= bgN;
  bgB /= bgN;

  // 3) Orta bölge (%20 - %80); arka plandan uzak pikseller aday olur
  final lo = (size * 0.2).round(), hi = (size * 0.8).round();
  final all = <List<double>>[];
  final cand = <List<double>>[];
  for (var y = lo; y < hi; y++) {
    for (var x = lo; x < hi; x++) {
      final p = px(x, y);
      all.add(p);
      final dr = p[0] - bgR, dg = p[1] - bgG, db = p[2] - bgB;
      // Karekök almamak için mesafenin karesini karşılaştırıyoruz.
      if (dr * dr + dg * dg + db * db >= kBgDistance * kBgDistance) cand.add(p);
    }
  }
  final pts = cand.length < 0.05 * all.length ? all : cand;

  // 4) k-means. Başlangıç merkezleri parlaklığa göre eşit aralıklı seçilir (deterministik).
  final kk = k < pts.length ? k : pts.length;
  double lum(List<double> p) => 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2];
  final order = List<int>.generate(pts.length, (i) => i)
    ..sort((a, b) {
      final c = lum(pts[a]).compareTo(lum(pts[b]));
      return c != 0 ? c : a.compareTo(b); // eşitlikte sıra sabit kalsın
    });
  final n = pts.length;
  final centers = <List<double>>[
    for (var i = 0; i < kk; i++) List<double>.from(pts[order[((i + 0.5) / kk * n).floor()]]),
  ];

  List<int> assign() {
    final labels = List<int>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      var best = 0;
      var bestD = double.infinity;
      for (var j = 0; j < kk; j++) {
        final dr = pts[i][0] - centers[j][0];
        final dg = pts[i][1] - centers[j][1];
        final db = pts[i][2] - centers[j][2];
        final d = dr * dr + dg * dg + db * db;
        if (d < bestD) {
          bestD = d;
          best = j;
        }
      }
      labels[i] = best;
    }
    return labels;
  }

  for (var it = 0; it < iters; it++) {
    final labels = assign();
    final sums = List.generate(kk, (_) => [0.0, 0.0, 0.0]);
    final counts = List<int>.filled(kk, 0);
    for (var i = 0; i < n; i++) {
      final l = labels[i];
      sums[l][0] += pts[i][0];
      sums[l][1] += pts[i][1];
      sums[l][2] += pts[i][2];
      counts[l]++;
    }
    for (var j = 0; j < kk; j++) {
      if (counts[j] > 0) {
        centers[j] = [sums[j][0] / counts[j], sums[j][1] / counts[j], sums[j][2] / counts[j]];
      }
    }
  }

  final labels = assign();
  final counts = List<int>.filled(kk, 0);
  for (final l in labels) {
    counts[l]++;
  }
  var best = 0;
  for (var j = 1; j < kk; j++) {
    if (counts[j] > counts[best]) best = j;
  }
  final c = centers[best];
  return rgbToHex(c[0].round(), c[1].round(), c[2].round());
}
