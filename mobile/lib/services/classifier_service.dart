import 'dart:typed_data';

import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;

import '../models/clothing_item.dart';

class Prediction {
  const Prediction(this.category, this.confidence);
  final Category category;
  final double confidence; // 0-1
}

/// Kıyafet türünü tanıyan TFLite modelini çalıştırır.
///
/// ÖNEMLİ: Model dosyası (assets/model/model.tflite) yoksa ya da yüklenemezse
/// uygulama ÇÖKMEZ; [isReady] false olur ve kullanıcı kategoriyi elle seçer.
/// Böylece model eğitilmeden de uygulamanın geri kalanı geliştirilip denenebilir.
class ClassifierService {
  Interpreter? _interpreter;
  List<String> _labels = [];
  static const int _size = 224;

  bool get isReady => _interpreter != null && _labels.isNotEmpty;

  Future<void> load() async {
    try {
      final labelText = await rootBundle.loadString('assets/model/labels.txt');
      _labels = labelText
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (_labels.length != Category.values.length) {
        debugPrint(
            'labels.txt ${_labels.length} satır içeriyor, ${Category.values.length} bekleniyordu.');
        _labels = [];
        return;
      }
      // flutter_litert sürümüne göre asset yolu "assets/..." ile ya da onsuz istenebilir;
      // ikisini de deniyoruz.
      for (final path in ['assets/model/model.tflite', 'model/model.tflite']) {
        try {
          _interpreter = await Interpreter.fromAsset(path);
          break;
        } catch (_) {
          // sıradaki yolu dene
        }
      }
      if (_interpreter == null)
        debugPrint('Model yüklenemedi: assets/model/model.tflite bulunamadı.');
    } catch (e) {
      debugPrint('Sınıflandırıcı yüklenemedi: $e');
      _interpreter = null;
    }
  }

  /// Fotoğrafın kategorisini tahmin eder. Model hazır değilse null döner.
  Future<Prediction?> predict(Uint8List bytes) async {
    final interpreter = _interpreter;
    if (interpreter == null || _labels.isEmpty) return null;

    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final small = img.copyResize(img.bakeOrientation(decoded),
        width: _size, height: _size);

    // Girdi: [1, 224, 224, 3], değerler 0-255 (normalizasyon modelin içinde yapılıyor).
    final input = [
      List.generate(
        _size,
        (y) => List.generate(_size, (x) {
          final px = small.getPixel(x, y);
          return [px.r.toDouble(), px.g.toDouble(), px.b.toDouble()];
        }),
      ),
    ];
    final output = [List<double>.filled(_labels.length, 0.0)];
    try {
      interpreter.run(input, output);
    } catch (e) {
      debugPrint('Tahmin başarısız: $e');
      return null;
    }

    final probs = output[0];
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    final cat = Category.fromKey(_labels[best]);
    if (cat == null) return null;
    return Prediction(cat, probs[best]);
  }

  void dispose() => _interpreter?.close();
}
