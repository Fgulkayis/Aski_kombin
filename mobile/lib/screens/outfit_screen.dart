import 'package:flutter/material.dart';

import '../data/wardrobe_store.dart';
import '../engine/outfit_engine.dart';
import '../models/clothing_item.dart';
import '../services/weather_service.dart';
import '../utils/color_utils.dart';
import 'wardrobe_screen.dart' show ItemImage;

/// Kombin sekmesi: hava durumu + etkinlik seçimi -> en iyi 3 kombin (puan ve açıklamayla).
class OutfitScreen extends StatefulWidget {
  const OutfitScreen({super.key});

  @override
  State<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends State<OutfitScreen> {
  final _weatherService = WeatherService();

  City _city = kCities.first;
  double _temp = 18;
  bool _rainy = false;
  bool _manual = false; // true: sıcaklığı kullanıcı kaydırıcıyla seçer
  bool _loadingWeather = false;
  String? _weatherNote;
  String _event = 'Günlük';

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    setState(() {
      _loadingWeather = true;
      _weatherNote = null;
    });
    final info = await _weatherService.fetch(_city);
    if (!mounted) return;
    setState(() {
      _loadingWeather = false;
      if (info == null) {
        _manual = true; // internet yoksa elle seçime geç
        _weatherNote = 'Hava durumu alınamadı; sıcaklığı elle ayarla.';
      } else {
        _temp = info.temperature;
        _rainy = info.isRainy;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bugün ne giysem?')),
      body: ListenableBuilder(
        listenable: wardrobe,
        builder: (context, _) {
          final items = wardrobe.items;
          final hint = missingHint(items);
          final suggestions = hint == null
              ? suggestOutfits(items, temp: _temp, event: _event)
              : <OutfitSuggestion>[];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _weatherCard(theme),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [for (final u in kUsages) ButtonSegment(value: u, label: Text(u))],
                selected: {_event},
                onSelectionChanged: (s) => setState(() => _event = s.first),
              ),
              const SizedBox(height: 16),
              if (hint != null)
                _infoCard(hint)
              else if (suggestions.isEmpty)
                _infoCard('Bu hava ve etkinlik için uygun kombin bulunamadı. Dolabına farklı parçalar eklemeyi dene.')
              else
                for (var i = 0; i < suggestions.length; i++)
                  _OutfitCard(rank: i + 1, suggestion: suggestions[i]),
            ],
          );
        },
      ),
    );
  }

  Widget _infoCard(String text) => Card(
        child: Padding(padding: const EdgeInsets.all(20), child: Text(text)),
      );

  Widget _weatherCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined),
                const SizedBox(width: 8),
                DropdownButton<City>(
                  value: _city,
                  underline: const SizedBox.shrink(),
                  items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c.name))],
                  onChanged: (c) {
                    if (c == null) return;
                    setState(() {
                      _city = c;
                      _manual = false;
                    });
                    _loadWeather();
                  },
                ),
                const Spacer(),
                if (_loadingWeather)
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Text('${_temp.toStringAsFixed(0)}°C', style: theme.textTheme.headlineSmall),
                IconButton(
                  tooltip: 'Yenile',
                  onPressed: _loadingWeather ? null : _loadWeather,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_rainy && !_manual)
              const Text('🌧️ Yağış var; su geçirmez ayakkabı ya da ceket düşünebilirsin.'),
            if (_weatherNote != null) Text(_weatherNote!, style: TextStyle(color: theme.colorScheme.error)),
            Row(
              children: [
                const Text('Elle ayarla'),
                Switch(value: _manual, onChanged: (v) => setState(() => _manual = v)),
              ],
            ),
            if (_manual)
              Slider(
                min: -5,
                max: 40,
                divisions: 45,
                value: _temp.clamp(-5, 40).toDouble(),
                label: '${_temp.toStringAsFixed(0)}°C',
                onChanged: (v) => setState(() => _temp = v),
              ),
          ],
        ),
      ),
    );
  }
}

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({required this.rank, required this.suggestion});
  final int rank;
  final OutfitSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Kombin $rank', style: theme.textTheme.titleMedium),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Uyum ${suggestion.displayScore}/100',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: suggestion.items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _Thumb(item: suggestion.items[i]),
              ),
            ),
            const SizedBox(height: 12),
            Text(suggestion.explanation, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await wardrobe.markWorn(suggestion.items);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kaydedildi: parçaların giyilme sayacı arttı.')),
                    );
                  }
                },
                icon: const Icon(Icons.check),
                label: const Text('Giydim'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.item});
  final ClothingItem item;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 92,
        height: 92,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ItemImage(item: item),
            Positioned(
              left: 4,
              bottom: 4,
              child: CircleAvatar(radius: 7, backgroundColor: colorFromHex(item.colorHex)),
            ),
          ],
        ),
      ),
    );
  }
}
