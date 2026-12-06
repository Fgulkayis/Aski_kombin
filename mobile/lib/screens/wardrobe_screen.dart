import 'dart:io';

import 'package:flutter/material.dart';

import '../data/wardrobe_store.dart';
import '../models/clothing_item.dart';
import '../services/classifier_service.dart';
import '../utils/color_utils.dart';
import 'add_item_screen.dart';

/// Dolap listesi: tüm kıyafetler ızgara halinde. Ekle (+) ve ayrıntı / sil / "Giydim".
class WardrobeScreen extends StatelessWidget {
  const WardrobeScreen({super.key, required this.classifier});
  final ClassifierService classifier;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dolabım')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AddItemScreen(classifier: classifier)),
        ),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Kıyafet ekle'),
      ),
      // ListenableBuilder: dolap değişince bu kısım otomatik yeniden çizilir.
      body: ListenableBuilder(
        listenable: wardrobe,
        builder: (context, _) {
          final items = wardrobe.items;
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Dolabın henüz boş.\nSağ alttaki butonla ilk kıyafetini ekle.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) => _ItemTile(item: items[i]),
          );
        },
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item});
  final ClothingItem item;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDetails(context, item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: ItemImage(item: item)),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  CircleAvatar(radius: 8, backgroundColor: colorFromHex(item.colorHex)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item.category.label, overflow: TextOverflow.ellipsis)),
                  Text('${item.wearCount}×', style: Theme.of(context).textTheme.labelMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, ClothingItem item) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.category.label, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Kullanım: ${item.usage}   •   ${item.wearCount} kez giyildi'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () async {
                      await wardrobe.markWorn([item]);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    icon: const Icon(Icons.check),
                    label: const Text('Giydim'),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (d) => AlertDialog(
                        title: const Text('Silinsin mi?'),
                        content: const Text('Bu kıyafet dolabından kalıcı olarak silinecek.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Sil')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await wardrobe.remove(item);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Sil'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kıyafet fotoğrafı; dosya yoksa rengin düz zemini gösterilir.
class ItemImage extends StatelessWidget {
  const ItemImage({super.key, required this.item, this.fit = BoxFit.cover});
  final ClothingItem item;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (item.imagePath.isNotEmpty && File(item.imagePath).existsSync()) {
      return Image.file(File(item.imagePath), fit: fit, cacheWidth: 400);
    }
    return ColoredBox(color: colorFromHex(item.colorHex));
  }
}
