// Kural motoru testleri. Çalıştırma (mobile/ klasöründen):  flutter test
//
// Beklenen değerler, Python prototipinden (ml/rule_engine) üretildi; yani
// bu testler Dart sürümünün Python ile AYNI sonucu verdiğini de doğrular.
import 'package:aski/engine/color_harmony.dart';
import 'package:aski/engine/dominant_color.dart';
import 'package:aski/engine/outfit_engine.dart';
import 'package:aski/models/clothing_item.dart';
import 'package:flutter_test/flutter_test.dart';

const navy = '#1F3A5F', beige = '#D9C3A5', jean = '#5B84B1', black = '#2B2B2B';
const white = '#FFFFFF', gray = '#9AA0A6', camel = '#B5835A', olive = '#7A8450';
const mustard = '#E0A526', pink = '#F48FB1', mint = '#5CC9A7', red = '#C0392B';
const lilac = '#B8A1F0', rose = '#E8467C';

final now = DateTime(2026, 12, 1, 9, 0);

ClothingItem item(int id, Category c, String hex, [String usage = 'Günlük']) =>
    ClothingItem(id: id, category: c, colorHex: hex, usage: usage);

List<ClothingItem> wardrobeItems() => [
      item(1, Category.top, navy),
      item(2, Category.top, white),
      item(3, Category.top, mustard),
      item(4, Category.sweater, gray),
      item(5, Category.pants, beige),
      item(6, Category.pants, jean),
      item(7, Category.pants, black, 'Resmi'),
      item(8, Category.skirtShorts, jean),
      item(9, Category.dress, lilac),
      item(10, Category.shoes, white),
      item(11, Category.shoes, black, 'Resmi'),
      item(12, Category.outerwear, camel),
    ];

/// Python testindeki synthetic_pixels ile aynı: arka plan + ortada dikdörtgen.
List<int> syntheticPixels(List<int> bg, List<int> fg, List<int> rect, {int size = 64}) {
  final out = List<int>.filled(size * size * 3, 0);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final inRect = y >= rect[0] && y < rect[1] && x >= rect[2] && x < rect[3];
      final c = inRect ? fg : bg;
      final o = (y * size + x) * 3;
      out[o] = c[0];
      out[o + 1] = c[1];
      out[o + 2] = c[2];
    }
  }
  return out;
}

int maxChannelDiff(String a, String b) {
  final x = hexToRgb(a), y = hexToRgb(b);
  var m = 0;
  for (var i = 0; i < 3; i++) {
    final d = (x[i] - y[i]).abs();
    if (d > m) m = d;
  }
  return m;
}

void main() {
  group('Renk uyumu', () {
    test('nötr renkler', () {
      for (final c in [navy, black, white, beige, jean, gray, camel, olive]) {
        expect(isNeutral(hexToHsl(c)), isTrue, reason: c);
      }
    });

    test('canlı renkler', () {
      for (final c in [mustard, pink, mint, red, lilac, rose]) {
        expect(isNeutral(hexToHsl(c)), isFalse, reason: c);
      }
    });

    test('HSL bilinen değer', () {
      final c = rgbToHsl(255, 0, 0);
      expect(c.h, closeTo(0, 1e-9));
      expect(c.s, closeTo(1, 1e-9));
      expect(c.l, closeTo(0.5, 1e-9));
    });

    test('ton mesafesi çemberi sarar', () {
      expect(hueDistance(350, 10), closeTo(20, 1e-9));
    });

    test('çift puanları', () {
      expect(pairScore(navy, beige), closeTo(0.85, 1e-9));
      expect(pairScore(navy, mustard), closeTo(0.90, 1e-9));
      expect(pairScore(red, rose), closeTo(0.80, 1e-9));
      expect(pairScore(red, mint), closeTo(0.65, 1e-9));
      expect(pairScore(red, lilac), closeTo(0.40, 1e-9));
      expect(pairScore(red, mint), closeTo(pairScore(mint, red), 1e-9));
    });

    test('çok canlı renk cezalı', () {
      final four = [red, mint, lilac, mustard];
      expect(vividCount(four), 4);
      var sum = 0.0;
      var n = 0;
      for (var i = 0; i < four.length; i++) {
        for (var j = i + 1; j < four.length; j++) {
          sum += pairScore(four[i], four[j]);
          n++;
        }
      }
      expect(comboColorScore(four), closeTo(sum / n * 0.6, 1e-9));
    });

    test('renk adları', () {
      expect(colorNameTr(navy), 'lacivert');
      expect(colorNameTr(black), 'siyah');
      expect(colorNameTr(white), 'beyaz');
      expect(colorNameTr(beige), 'bej');
      expect(colorNameTr(jean), 'kot mavisi');
      expect(colorNameTr(mustard), 'sarı');
      expect(colorNameTr(pink), 'pembe');
    });
  });

  group('Baskın renk', () {
    test('beyaz zeminde lacivert tişört', () {
      final px = syntheticPixels([255, 255, 255], [31, 58, 95], [14, 56, 16, 48]);
      expect(maxChannelDiff(dominantColorFromRgb(px), navy), lessThanOrEqualTo(2));
    });

    test('gri zeminde pembe tişört', () {
      final px = syntheticPixels([200, 200, 200], [244, 143, 177], [14, 56, 16, 48]);
      expect(maxChannelDiff(dominantColorFromRgb(px), pink), lessThanOrEqualTo(2));
    });

    test('beyaz zeminde beyaz tişört (tüm piksellere düşer)', () {
      final px = syntheticPixels([255, 255, 255], [255, 255, 255], [14, 56, 16, 48]);
      expect(maxChannelDiff(dominantColorFromRgb(px), white), lessThanOrEqualTo(2));
    });
  });

  group('Kombin motoru', () {
    test('aday sayısı: (4 üst x 4 alt x 2 ayakkabı) + (1 elbise x 2) = 34, dış giyim hariç', () {
      final noOuter = wardrobeItems().where((i) => i.category != Category.outerwear).toList();
      expect(generateCandidates(noOuter).length, 34);
    });

    test('ideal sıcaklık ve hava puanı', () {
      expect(idealWarmth(30), closeTo(2.0, 1e-9));
      expect(idealWarmth(18), closeTo(4.0, 1e-9));
      expect(idealWarmth(10), closeTo(6.0, 1e-9));
      expect(idealWarmth(-20), closeTo(9.0, 1e-9));
      final w = wardrobeItems();
      final combo = [w[0], w[4], w[9]]; // üst + pantolon + ayakkabı = 3
      expect(weatherScore(combo, 22), closeTo(1.0, 1e-9));
      expect(weatherScore(combo, 10), closeTo(0.25, 1e-9));
    });

    test('sıcakta kazak ve mont yok', () {
      for (final s in suggestOutfits(wardrobeItems(), temp: 30, event: 'Günlük', now: now, count: 10)) {
        final cats = s.items.map((i) => i.category).toSet();
        expect(cats.contains(Category.sweater), isFalse);
        expect(cats.contains(Category.outerwear), isFalse);
      }
    });

    test('soğukta şort yok, dış giyim var', () {
      final res = suggestOutfits(wardrobeItems(), temp: 5, event: 'Günlük', now: now, count: 10);
      expect(res, isNotEmpty);
      for (final s in res) {
        final cats = s.items.map((i) => i.category).toSet();
        expect(cats.contains(Category.skirtShorts), isFalse);
        expect(cats.contains(Category.outerwear), isTrue);
      }
    });

    test('Python ile aynı sonuçlar (18°C, Günlük)', () {
      final res = suggestOutfits(wardrobeItems(), temp: 18, event: 'Günlük', now: now);
      expect(res.map((s) => s.idKey).toList(), ['9,10,12', '4,5,10', '3,6,10']);
      expect(res[0].total, closeTo(94.167, 0.001));
      expect(res[1].total, closeTo(90.0, 0.001));
      expect(res[2].total, closeTo(89.167, 0.001));
      expect(
        res[0].explanation,
        "Mor elbise, beyaz ayakkabı ve kahverengi ceket/mont. "
        "Tek canlı renk var, diğerleri nötr olduğu için denge iyi. "
        "18°C için uygun. 'Günlük' kullanıma uygun.",
      );
    });

    test('Python ile aynı sonuçlar (30°C ve 5°C ve Resmi)', () {
      var res = suggestOutfits(wardrobeItems(), temp: 30, event: 'Günlük', now: now);
      expect(res.map((s) => s.idKey).toList(), ['3,8,10', '9,10', '1,5,10']);
      res = suggestOutfits(wardrobeItems(), temp: 5, event: 'Günlük', now: now);
      expect(res.map((s) => s.idKey).toList(), ['4,5,10,12', '4,6,10,12', '3,6,11,12']);
      res = suggestOutfits(wardrobeItems(), temp: 18, event: 'Resmi', now: now);
      expect(res.map((s) => s.idKey).toList(), ['9,11,12', '4,7,11', '3,5,11']);
    });

    test('önerilen kombinler birbirinden farklı (en çok 1 ortak parça)', () {
      final res = suggestOutfits(wardrobeItems(), temp: 18, event: 'Günlük', now: now);
      for (var i = 0; i < res.length; i++) {
        for (var j = i + 1; j < res.length; j++) {
          final a = res[i].items.map((x) => x.id).toSet();
          final shared = res[j].items.where((x) => a.contains(x.id)).length;
          expect(shared, lessThanOrEqualTo(1));
        }
      }
    });

    test('yakın zamanda giyilen parça çeşitlilik puanını düşürür', () {
      final fresh = suggestOutfits(wardrobeItems(), temp: 18, event: 'Günlük', now: now, count: 1).first;
      final worn = wardrobeItems()
          .map((i) => fresh.items.any((f) => f.id == i.id)
              ? i.copyWith(lastWorn: now.subtract(const Duration(days: 1)))
              : i)
          .toList();
      final after = suggestOutfits(worn, temp: 18, event: 'Günlük', now: now, count: 50)
          .where((s) => s.idKey == fresh.idKey)
          .toList();
      expect(after, isNotEmpty);
      expect(after.first.varietyScore, closeTo(0.0, 1e-9));
      expect(after.first.total, lessThan(fresh.total));
    });

    test('eksik parça ipucu', () {
      expect(missingHint([item(1, Category.top, navy)]), isNotNull);
      expect(missingHint([item(1, Category.top, navy), item(2, Category.shoes, white)]), isNotNull);
      expect(missingHint(wardrobeItems()), isNull);
    });
  });
}
