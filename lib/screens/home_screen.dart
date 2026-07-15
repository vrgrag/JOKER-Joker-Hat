import 'package:flutter/material.dart';

import '../bridge/insight.dart';
import '../core/app_colors.dart';
import '../core/assets.dart';
import '../services/prefs_service.dart';
import '../widgets/fancy_button.dart';
import 'game_screen.dart';
import 'webview_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _bestScore = 0;
  late final AnimationController _floatController;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    Insight.screen('menu');
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await PrefsService.instance();
    if (!mounted) return;
    setState(() => _bestScore = prefs.bestScore);
    if (!prefs.tutorialSeen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showHowToPlay(auto: true));
      await prefs.markTutorialSeen();
    }
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  void _showHowToPlay({bool auto = false}) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (context) => const _HowToPlayDialog(),
    );
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WebViewScreen(title: title, url: url)),
    );
  }

  Future<void> _play() async {
    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => const GameScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
    _loadPrefs();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepPurple,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AppAssets.background, fit: BoxFit.cover),
          DecoratedBox(decoration: BoxDecoration(gradient: AppColors.stageVignette)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      onPressed: () => _showHowToPlay(),
                      icon: const Icon(Icons.help_outline_rounded,
                          color: AppColors.goldBright, size: 30),
                      tooltip: 'How to play',
                    ),
                  ),
                  const Spacer(flex: 2),
                  AnimatedBuilder(
                    animation: _floatController,
                    builder: (context, child) {
                      final dy = -6 + 12 * _floatController.value;
                      return Transform.translate(offset: Offset(0, dy), child: child);
                    },
                    child: Image.asset(
                      AppAssets.gameName,
                      width: 280,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(AppAssets.luckyStar, width: 22, height: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Best: $_bestScore',
                          style: const TextStyle(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 3),
                  FancyButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    width: 220,
                    height: 68,
                    fontSize: 26,
                    onPressed: _play,
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FancyButton(
                        label: 'Privacy Policy',
                        filled: false,
                        fontSize: 14,
                        height: 44,
                        onPressed: () => _openWeb(
                          'Privacy Policy',
                          'https://jokerhaat.com/privacy-policy.html',
                        ),
                      ),
                      const SizedBox(width: 14),
                      FancyButton(
                        label: 'Support',
                        filled: false,
                        fontSize: 14,
                        height: 44,
                        onPressed: () => _openWeb(
                          'Support',
                          'https://jokerhaat.com/support.html',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToPlayDialog extends StatelessWidget {
  const _HowToPlayDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
        decoration: BoxDecoration(
          color: AppColors.royalPurple,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AppAssets.hat, height: 74),
            const SizedBox(height: 10),
            const Text(
              'How to Play',
              style: TextStyle(
                color: AppColors.goldBright,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            const _TutorialLine(
              icon: Icons.flash_on_rounded,
              text: 'A magic glow flashes on a pedestal a split second before the hat teleports there.',
            ),
            const _TutorialLine(
              icon: Icons.touch_app_rounded,
              text: 'Tap that pedestal fast! Guess right and a magic wave clears nearby enemies.',
            ),
            const _TutorialLine(
              icon: Icons.favorite_rounded,
              text: 'Enemies that reach the stage cost you a life. Don\'t let them through!',
            ),
            const _TutorialLine(
              icon: Icons.auto_awesome_rounded,
              text: 'Chain guesses for a combo — at 6 in a row you unleash Hat Magic and clear the whole screen!',
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FancyButton(
                label: "Got it!",
                height: 50,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorialLine extends StatelessWidget {
  const _TutorialLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
