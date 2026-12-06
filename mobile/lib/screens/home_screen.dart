import 'package:flutter/material.dart';

import '../services/classifier_service.dart';
import 'outfit_screen.dart';
import 'wardrobe_screen.dart';

/// Alt menülü ana iskelet: "Kombin" ve "Dolabım" sekmeleri.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.classifier});
  final ClassifierService classifier;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack: sekme değişince ekranların durumu (seçili sıcaklık vb.) korunur.
      body: IndexedStack(
        index: _index,
        children: [
          const OutfitScreen(),
          WardrobeScreen(classifier: widget.classifier),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'Kombin'),
          NavigationDestination(icon: Icon(Icons.checkroom_outlined), selectedIcon: Icon(Icons.checkroom), label: 'Dolabım'),
        ],
      ),
    );
  }
}
