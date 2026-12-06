// Kombin öneri motoru (ml/rule_engine/outfit_engine.py ile aynı mantık).
//
// Akış:
//   1) ÜRET   : dolaptaki parçalardan tüm olası kombinleri çıkar
//   2) ELE    : hava durumuna uymayanları çıkar
//   3) PUANLA : renk + etkinlik + hava + çeşitlilik
//   4) SEÇ    : birbirinden farklı en iyi 3 kombini sun
//
// Kombin tipleri: (üst + alt + ayakkabı) veya (elbise + ayakkabı).
// Soğukta/serinde isteğe bağlı olarak bir dış giyim eklenir.
//
// Puan = 100 * (0.5*renk + 0.2*etkinlik + 0.2*hava + 0.1*çeşitlilik)
import 'dart:math' as math;

import '../models/clothing_item.dart';
import 'color_harmony.dart';

/// Puan ağırlıkları. Denemelerle ayarlanabilir; toplamları 1 olmalı.
const double kWeightColor = 0.5;
const double kWeightUsage = 0.2;
const double kWeightWeather = 0.2;
const double kWeightVariety = 0.1;

class OutfitSuggestion {
  OutfitSuggestion({
    required this.items,
    required this.total,
    required this.colorScore,
    required this.usageScore,
    required this.weatherScore,
    required this.varietyScore,
    required this.explanation,
    required this.wearSum,
    required this.idKey,
  });

  final List<ClothingItem> items;
  final double total; // 0-100
  final double colorScore; // 0-1
  final double usageScore;
  final double weatherScore;
  final double varietyScore;
  final String explanation;
  final int wearSum;
  final String idKey;

  int get displayScore => total.round();
}

bool _isTop(Category c) => c == Category.top || c == Category.sweater;
bool _isBottom(Category c) => c == Category.pants || c == Category.skirtShorts;

// ---------------------------------------------------------------- 1) ÜRET
List<List<ClothingItem>> generateCandidates(List<ClothingItem> items) {
  final tops = items.where((i) => _isTop(i.category)).toList();
  final bottoms = items.where((i) => _isBottom(i.category)).toList();
  final dresses = items.where((i) => i.category == Category.dress).toList();
  final shoes = items.where((i) => i.category == Category.shoes).toList();
  final outers = items.where((i) => i.category == Category.outerwear).toList();

  final base = <List<ClothingItem>>[];
  for (final shoe in shoes) {
    for (final t in tops) {
      for (final b in bottoms) {
        base.add([t, b, shoe]);
      }
    }
    for (final d in dresses) {
      base.add([d, shoe]);
    }
  }

  final result = <List<ClothingItem>>[...base]; // dış giyimsiz hali
  for (final combo in base) {
    for (final o in outers) {
      result.add([...combo, o]); // dış giyimli halleri
    }
  }
  return result;
}

// ------------------------------------------------------------------ 2) ELE
bool isEliminated(List<ClothingItem> combo, double temp, bool hasOuterwear) {
  final cats = combo.map((i) => i.category).toSet();
  if (temp >= 24 && (cats.contains(Category.sweater) || cats.contains(Category.outerwear))) {
    return true; // sıcakta kazak / mont olmaz
  }
  if (temp < 12 && cats.contains(Category.skirtShorts)) {
    return true; // soğukta şort / etek olmaz
  }
  if (temp < 10 && hasOuterwear && !cats.contains(Category.outerwear)) {
    return true; // çok soğukta, elde varsa dış giyim şart
  }
  return false;
}

// ---------------------------------------------------------------- 3) PUANLA
/// Sıcaklığa göre ideal toplam "sıcak tutma" değeri (2 ile 9 arasında).
double idealWarmth(double temp) =>
    math.min(9.0, math.max(2.0, 2.0 + (26.0 - temp) * 0.25));

double weatherScore(List<ClothingItem> combo, double temp) {
  final warmth = combo.fold<double>(0, (s, i) => s + i.category.warmth);
  return 1.0 - math.min((warmth - idealWarmth(temp)).abs() / 4.0, 1.0);
}

double usageScore(List<ClothingItem> combo, String event) {
  double sum = 0;
  for (final it in combo) {
    if (it.usage == event) {
      sum += 1.0;
    } else if (it.usage == 'Günlük') {
      sum += 0.5; // "Günlük" parçalar çoğu yerde idare eder
    }
  }
  return sum / combo.length;
}

/// Son 3 günde giyilen parça oranı ne kadar azsa o kadar iyi.
double varietyScore(List<ClothingItem> combo, DateTime now) {
  var recent = 0;
  for (final it in combo) {
    final w = it.lastWorn;
    if (w != null && now.difference(w) < const Duration(days: 3)) recent++;
  }
  return 1.0 - recent / combo.length;
}

String _joinTr(List<String> parts) {
  if (parts.length == 1) return parts.first;
  return '${parts.sublist(0, parts.length - 1).join(', ')} ve ${parts.last}';
}

String _explain(List<ClothingItem> combo, double colorS, double usageS, double weatherS,
    double temp, String event) {
  final names = combo.map((i) => '${colorNameTr(i.colorHex)} ${i.category.label.toLowerCase()}').toList();
  names[0] = names[0][0].toUpperCase() + names[0].substring(1);

  final vivid = vividCount(combo.map((i) => i.colorHex).toList());
  String colorTxt;
  if (vivid == 0) {
    colorTxt = 'Nötr renkler birbiriyle uyumlu.';
  } else if (vivid == 1) {
    colorTxt = 'Tek canlı renk var, diğerleri nötr olduğu için denge iyi.';
  } else if (colorS >= 0.75) {
    colorTxt = 'Canlı renkler yakın tonlarda olduğu için uyumlu.';
  } else if (colorS >= 0.55) {
    colorTxt = 'Canlı renkler orta düzeyde uyumlu.';
  } else {
    colorTxt = 'Birden fazla canlı renk var, uyum düşük.';
  }

  final t = temp.toStringAsFixed(0);
  final warmth = combo.fold<double>(0, (s, i) => s + i.category.warmth);
  String weatherTxt;
  if (weatherS >= 0.75) {
    weatherTxt = '$t°C için uygun.';
  } else if (warmth > idealWarmth(temp)) {
    weatherTxt = '$t°C için biraz kalın.';
  } else {
    weatherTxt = '$t°C için biraz ince.';
  }

  String usageTxt;
  if (usageS >= 0.99) {
    usageTxt = "'$event' kullanıma uygun.";
  } else if (usageS >= 0.5) {
    usageTxt = "'$event' için kısmen uygun.";
  } else {
    usageTxt = "'$event' için pek uygun değil.";
  }

  return '${_joinTr(names)}. $colorTxt $weatherTxt $usageTxt';
}

OutfitSuggestion scoreCombo(List<ClothingItem> combo, double temp, String event, DateTime now) {
  final c = comboColorScore(combo.map((i) => i.colorHex).toList());
  final u = usageScore(combo, event);
  final w = weatherScore(combo, temp);
  final v = varietyScore(combo, now);
  final total = 100.0 * (kWeightColor * c + kWeightUsage * u + kWeightWeather * w + kWeightVariety * v);
  final ids = combo.map((i) => i.id).toList()..sort();
  return OutfitSuggestion(
    items: combo,
    total: total,
    colorScore: c,
    usageScore: u,
    weatherScore: w,
    varietyScore: v,
    explanation: _explain(combo, c, u, w, temp, event),
    wearSum: combo.fold<int>(0, (s, i) => s + i.wearCount),
    idKey: ids.join(','),
  );
}

// ------------------------------------------------------------------ 4) SEÇ
int _overlap(OutfitSuggestion a, OutfitSuggestion b) {
  final idsA = a.items.map((i) => i.id).toSet();
  return b.items.where((i) => idsA.contains(i.id)).length;
}

/// Tam sıralama: puan (çoktan aza), eşitlikte az giyilenler, sonra kimlik.
/// Tam sıralama olduğu için Dart'ın kararsız sort'u sonucu değiştirmez.
int _compare(OutfitSuggestion a, OutfitSuggestion b) {
  final byTotal = b.total.compareTo(a.total);
  if (byTotal != 0) return byTotal;
  final byWear = a.wearSum.compareTo(b.wearSum);
  if (byWear != 0) return byWear;
  return a.idKey.compareTo(b.idKey);
}

List<OutfitSuggestion> selectDiverse(List<OutfitSuggestion> scored, {int count = 3}) {
  final chosen = <OutfitSuggestion>[];
  for (final s in scored) {
    if (chosen.length >= count) break;
    if (chosen.every((c) => _overlap(c, s) <= 1)) chosen.add(s);
  }
  if (chosen.length < count) {
    // Yeterince farklı kombin yoksa kalanlardan doldur
    for (final s in scored) {
      if (chosen.length >= count) break;
      if (!chosen.any((c) => identical(c, s))) chosen.add(s);
    }
  }
  chosen.sort(_compare);
  return chosen;
}

List<OutfitSuggestion> suggestOutfits(
  List<ClothingItem> items, {
  required double temp,
  required String event,
  DateTime? now,
  int count = 3,
}) {
  final t = now ?? DateTime.now();
  final hasOuter = items.any((i) => i.category == Category.outerwear);
  final candidates = generateCandidates(items).where((c) => !isEliminated(c, temp, hasOuter));
  final scored = candidates.map((c) => scoreCombo(c, temp, event, t)).toList()..sort(_compare);
  return selectDiverse(scored, count: count);
}

/// Kombin çıkarmak için dolapta ne eksik? (Her şey tamamsa null)
String? missingHint(List<ClothingItem> items) {
  final cats = items.map((i) => i.category).toSet();
  if (!cats.contains(Category.shoes)) return 'Önce en az bir ayakkabı ekle.';
  final hasPair = cats.any(_isTop) && cats.any(_isBottom);
  if (!cats.contains(Category.dress) && !hasPair) {
    return 'Kombin için en az bir üst ve bir alt (ya da bir elbise) ekle.';
  }
  return null;
}
