import 'dart:io';

import 'package:flutter/foundation.dart' hide Category;

import '../models/clothing_item.dart';
import 'wardrobe_database.dart';

/// Dolabın uygulama içindeki "tek doğru kaynağı".
/// Ekranlar bunu dinler (ListenableBuilder); değişince kendilerini yeniler.
class WardrobeStore extends ChangeNotifier {
  final WardrobeDatabase _db = WardrobeDatabase();
  List<ClothingItem> _items = [];
  bool _loaded = false;

  List<ClothingItem> get items => List.unmodifiable(_items);
  bool get loaded => _loaded;

  Future<void> load() async {
    _items = await _db.getAll();
    _loaded = true;
    notifyListeners();
  }

  Future<void> add({
    required Category category,
    required String colorHex,
    required String usage,
    required String imagePath,
  }) async {
    await _db.insert(
        category: category,
        colorHex: colorHex,
        usage: usage,
        imagePath: imagePath);
    await load();
  }

  Future<void> remove(ClothingItem item) async {
    await _db.delete(item.id);
    if (item.imagePath.isNotEmpty) {
      final f = File(item.imagePath);
      if (await f.exists()) await f.delete(); // telefonda yer kaplamasın
    }
    await load();
  }

  Future<void> markWorn(List<ClothingItem> worn) async {
    await _db.markWorn(worn.map((i) => i.id).toList());
    await load();
  }
}

/// Basit olması için uygulama genelinde tek bir örnek kullanıyoruz.
final WardrobeStore wardrobe = WardrobeStore();
