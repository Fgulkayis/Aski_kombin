import 'package:flutter/material.dart';

/// "#RRGGBB" -> Flutter Color
Color colorFromHex(String hex) {
  final h = hex.replaceFirst('#', '');
  return Color(int.parse('FF$h', radix: 16));
}

/// Kullanıcının yanlış bulduğu rengi düzeltebilmesi için hazır renk paleti.
const List<String> kPaletteHex = [
  '#FFFFFF', '#2B2B2B', '#9AA0A6', '#D9C3A5', '#B5835A', '#1F3A5F',
  '#5B84B1', '#7A8450', '#C0392B', '#E8467C', '#F48FB1', '#E0A526',
  '#E67E22', '#5CC9A7', '#B8A1F0', '#6C3483',
];
