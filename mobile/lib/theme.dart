import 'package:flutter/material.dart';

/// Askı'nın pembe teması (Material 3). Tüm renkler bu tohum renkten türetilir.
const Color kBrandPink = Color(0xFFE8467C);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kBrandPink, brightness: Brightness.light);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFFFF7FA),
    appBarTheme: AppBarTheme(
      backgroundColor: const Color(0xFFFFF7FA),
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}
