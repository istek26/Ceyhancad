// CeyhanCAD — profesyonel, hafif ve çok platformlu 2D CAD.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'editor_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0xFF0B1220),
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF111A2E),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const CeyhanCadApp());
}

class CeyhanCadApp extends StatelessWidget {
  const CeyhanCadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CeyhanCAD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF38BDF8),
          brightness: Brightness.dark,
          surface: const Color(0xFF0B1220),
        ),
        scaffoldBackgroundColor: const Color(0xFF0B1220),
        dialogTheme: const DialogThemeData(
          backgroundColor: Color(0xFF16213A),
        ),
        tooltipTheme: TooltipThemeData(
          waitDuration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            color: const Color(0xFF16213A),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF24304D)),
          ),
          textStyle:
              const TextStyle(color: Color(0xFFDBE4F5), fontSize: 12),
        ),
      ),
      home: const EditorScreen(),
    );
  }
}
