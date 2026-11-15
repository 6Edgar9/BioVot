import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/biometric_screen.dart';
import 'screens/voting_screen.dart';

void main() {
  runApp(const QoriApp());
}

class QoriApp extends StatelessWidget {
  const QoriApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QoriApp - Votación Blockchain',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0E17),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFF00E676),
          surface: Color(0xFF131B2E),
          surfaceContainerHighest: Color(0xFF1E293B),
          error: Color(0xFFFF5252),
          onPrimary: Color(0xFF0A0E17),
          onSecondary: Color(0xFF0A0E17),
          onSurface: Color(0xFFE2E8F0),
        ),
        fontFamily: 'Roboto',
        cardTheme: CardThemeData(
          color: const Color(0xFF131B2E),
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF1E293B), width: 1.2),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00E5FF),
            foregroundColor: const Color(0xFF0A0E17),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 4,
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              letterSpacing: 0.8,
            ),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0A0E17),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Color(0xFF00E5FF),
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
          iconTheme: IconThemeData(color: Color(0xFF00E5FF)),
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const HomeScreen(),
        '/biometric': (context) => const BiometricScreen(),
        '/voting': (context) => const VotingScreen(nullifierSeed: 'mock_seed_preview'),
      },
    );
  }
}
