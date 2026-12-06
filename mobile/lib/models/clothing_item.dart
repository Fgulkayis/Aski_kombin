/// Kıyafet kategorileri. `key` değerleri ML tarafındaki sınıf adlarıyla (labels.txt)
/// ve veritabanındaki kayıtlarla birebir aynıdır; değiştirme.
enum Category {
  top('top', 'Üst', 1.0),
  sweater('sweater', 'Kazak', 2.5),
  pants('pants', 'Pantolon', 2.0),
  skirtShorts('skirt_shorts', 'Etek/Şort', 1.0),
  dress('dress', 'Elbise', 1.5),
  outerwear('outerwear', 'Ceket/Mont', 2.5),
  shoes('shoes', 'Ayakkabı', 0.0);

  const Category(this.key, this.label, this.warmth);

  /// ML modelinin ve veritabanının kullandığı ad.
  final String key;

  /// Ekranda gösterilen Türkçe ad.
  final String label;

  /// "Sıcak tutma" değeri: kombinin havaya uygunluğu bu değerlerin toplamıyla ölçülür.
  final double warmth;

  static Category? fromKey(String key) {
    for (final c in Category.values) {
      if (c.key == key) return c;
    }
    return null;
  }
}

/// Etkinlik / kullanım türleri.
const List<String> kUsages = ['Günlük', 'Resmi', 'Spor'];

/// Dolaptaki tek bir kıyafet.
class ClothingItem {
  ClothingItem({
    required this.id,
    required this.category,
    required this.colorHex,
    this.usage = 'Günlük',
    this.imagePath = '',
    this.wearCount = 0,
    this.lastWorn,
  });

  final int id;
  final Category category;

  /// Baskın renk, "#RRGGBB" biçiminde.
  final String colorHex;
  final String usage;

  /// Telefondaki fotoğraf dosyasının yolu (testlerde boş olabilir).
  final String imagePath;
  final int wearCount;
  final DateTime? lastWorn;

  ClothingItem copyWith({int? wearCount, DateTime? lastWorn}) => ClothingItem(
        id: id,
        category: category,
        colorHex: colorHex,
        usage: usage,
        imagePath: imagePath,
        wearCount: wearCount ?? this.wearCount,
        lastWorn: lastWorn ?? this.lastWorn,
      );
}
