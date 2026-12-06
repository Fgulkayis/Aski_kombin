import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/wardrobe_store.dart';
import '../models/clothing_item.dart';
import '../services/classifier_service.dart';
import '../services/color_service.dart';
import '../utils/color_utils.dart';

/// Kıyafet ekleme: fotoğraf çek/seç -> tür ve renk otomatik bulunur -> istersen düzelt -> kaydet.
class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key, required this.classifier});
  final ClassifierService classifier;

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _picker = ImagePicker();
  final _colorService = ColorService();

  Uint8List? _bytes;
  bool _analyzing = false;
  bool _saving = false;
  Category? _category;
  Prediction? _prediction;
  String? _detectedHex; // otomatik bulunan renk
  String _colorHex = '#808080'; // seçili renk
  String _usage = 'Günlük';

  Future<void> _pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 800, // büyük fotoğrafı küçük al: hem hızlı hem az yer kaplar
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _analyzing = true;
      _prediction = null;
      _category = null;
    });

    // Tür tahmini ve renk analizi birlikte çalışır.
    final results = await Future.wait<Object?>([
      widget.classifier.predict(bytes),
      _colorService.dominantColor(bytes),
    ]);
    if (!mounted) return;
    final pred = results[0] as Prediction?;
    final hex = results[1] as String;
    setState(() {
      _prediction = pred;
      _category = pred?.category;
      _detectedHex = hex;
      _colorHex = hex;
      _analyzing = false;
    });
  }

  Future<void> _save() async {
    final bytes = _bytes;
    final category = _category;
    if (bytes == null || category == null) return;
    setState(() => _saving = true);

    // Fotoğrafı uygulamanın kendi klasörüne kaydet (galeriden silinse bile kalsın).
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'items'));
    if (!await folder.exists()) await folder.create(recursive: true);
    final path = p.join(folder.path, '${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(path).writeAsBytes(bytes);

    await wardrobe.add(category: category, colorHex: _colorHex, usage: _usage, imagePath: path);
    if (mounted) Navigator.of(context).pop();
  }

  String _hint() {
    final pred = _prediction;
    if (pred != null) {
      return 'Model tahmini: ${pred.category.label} (%${(pred.confidence * 100).round()}). '
          'Yanlışsa aşağıdan düzelt.';
    }
    if (!widget.classifier.isReady) {
      return 'Tanıma modeli henüz eklenmemiş; kategoriyi aşağıdan seç.';
    }
    return 'Tür tanınamadı; kategoriyi aşağıdan seç.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = <String>[if (_detectedHex != null) _detectedHex!, ...kPaletteHex];

    return Scaffold(
      appBar: AppBar(title: const Text('Kıyafet ekle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AspectRatio(
            aspectRatio: 1.2,
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: _bytes == null
                  ? const Center(child: Text('Önce bir fotoğraf ekle'))
                  : Image.memory(_bytes!, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _analyzing ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _analyzing ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
          if (_analyzing) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            const Text('Tür ve renk analiz ediliyor...'),
          ],
          if (_bytes != null && !_analyzing) ...[
            const SizedBox(height: 20),
            Text(_hint(), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Text('Kategori', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in Category.values)
                  ChoiceChip(
                    label: Text(c.label),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Renk', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final hex in palette)
                  GestureDetector(
                    onTap: () => setState(() => _colorHex = hex),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: colorFromHex(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _colorHex == hex ? theme.colorScheme.primary : Colors.black26,
                          width: _colorHex == hex ? 3 : 1,
                        ),
                      ),
                      child: hex == _detectedHex
                          ? const Icon(Icons.auto_awesome, size: 16, color: Colors.grey)
                          : null,
                    ),
                  ),
              ],
            ),
            if (_detectedHex != null)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('✨ işaretli renk otomatik bulunan renktir.', style: TextStyle(fontSize: 12)),
              ),
            const SizedBox(height: 20),
            Text('Kullanım', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [for (final u in kUsages) ButtonSegment(value: u, label: Text(u))],
              selected: {_usage},
              onSelectionChanged: (s) => setState(() => _usage = s.first),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: (_category == null || _saving) ? null : _save,
              child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Dolaba ekle'),
            ),
          ],
        ],
      ),
    );
  }
}
