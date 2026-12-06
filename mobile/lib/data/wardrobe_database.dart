import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/clothing_item.dart';

/// SQLite veritabanı: dolaptaki kıyafetler telefonda burada saklanır.
/// İnternet gerekmez, uygulama kapanınca veri kaybolmaz.
class WardrobeDatabase {
  Database? _db;

  Future<Database> _open() async {
    final existing = _db;
    if (existing != null) return existing;
    final path = p.join(await getDatabasesPath(), 'aski.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE items(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category TEXT NOT NULL,
            color_hex TEXT NOT NULL,
            usage TEXT NOT NULL,
            image_path TEXT NOT NULL,
            wear_count INTEGER NOT NULL DEFAULT 0,
            last_worn INTEGER,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
    _db = db;
    return db;
  }

  ClothingItem _fromRow(Map<String, Object?> r) {
    final lastWorn = r['last_worn'] as int?;
    return ClothingItem(
      id: r['id'] as int,
      category: Category.fromKey(r['category'] as String) ?? Category.top,
      colorHex: r['color_hex'] as String,
      usage: r['usage'] as String,
      imagePath: r['image_path'] as String,
      wearCount: r['wear_count'] as int,
      lastWorn: lastWorn == null ? null : DateTime.fromMillisecondsSinceEpoch(lastWorn),
    );
  }

  Future<List<ClothingItem>> getAll() async {
    final db = await _open();
    final rows = await db.query('items', orderBy: 'created_at DESC');
    return rows.map(_fromRow).toList();
  }

  Future<void> insert({
    required Category category,
    required String colorHex,
    required String usage,
    required String imagePath,
  }) async {
    final db = await _open();
    await db.insert('items', {
      'category': category.key,
      'color_hex': colorHex,
      'usage': usage,
      'image_path': imagePath,
      'wear_count': 0,
      'last_worn': null,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> delete(int id) async {
    final db = await _open();
    await db.delete('items', where: 'id = ?', whereArgs: [id]);
  }

  /// "Giydim" butonu: sayaç +1, son giyilme zamanı şimdi.
  Future<void> markWorn(List<int> ids) async {
    final db = await _open();
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = db.batch();
    for (final id in ids) {
      batch.rawUpdate(
        'UPDATE items SET wear_count = wear_count + 1, last_worn = ? WHERE id = ?',
        [now, id],
      );
    }
    await batch.commit(noResult: true);
  }
}
