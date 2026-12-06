import 'package:flutter/material.dart';

import 'data/wardrobe_store.dart';
import 'screens/home_screen.dart';
import 'services/classifier_service.dart';
import 'theme.dart';

Future<void> main() async {
  // async işlemlerden (veritabanı, model) önce Flutter'ın hazır olmasını sağlar.
  WidgetsFlutterBinding.ensureInitialized();
  final classifier = ClassifierService();
  await classifier.load(); // model yoksa hata vermez, isReady=false kalır
  await wardrobe.load(); // telefondaki kayıtlı dolabı oku
  runApp(AskiApp(classifier: classifier));
}

class AskiApp extends StatelessWidget {
  const AskiApp({super.key, required this.classifier});
  final ClassifierService classifier;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Askı',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomeScreen(classifier: classifier),
    );
  }
}
