import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try { await dotenv.load(fileName: ".env"); } catch (_) {}
  runApp(const PkotApp());
}

class PkotApp extends StatelessWidget {
  const PkotApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pkot',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      debugShowCheckedModeBanner: false,
      home: const HomeScreen(),
    );
  }
}
