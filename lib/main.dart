import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_colors.dart';
import 'screens/loading_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JokerHatApp());
}

class JokerHatApp extends StatelessWidget {
  const JokerHatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Joker Hat',
      debugShowCheckedModeBanner: false,
      // The game is English-only by design.
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: AppColors.gold,
        scaffoldBackgroundColor: AppColors.deepPurple,
        fontFamily: null,
        brightness: Brightness.dark,
      ),
      home: const AppRoot(),
    );
  }
}

/// Wraps the whole app in an [AnnotatedRegion] so the system status bar
/// always matches the dark carnival theme, and kicks off on the loading
/// screen.
class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.deepPurple,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: const LoadingScreen(),
    );
  }
}
