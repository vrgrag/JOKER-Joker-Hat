import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_colors.dart';
import '../core/assets.dart';
import '../services/prefs_service.dart';
import '../widgets/loading_dots_text.dart';
import '../widgets/progress_bar.dart';
import 'home_screen.dart';

/// The very first screen the player sees. It supports both portrait and
/// landscape (the only screen in the app allowed to rotate) and drives a
/// left-to-right progress bar strictly from real app-readiness signals
/// (asset precaching + preference loading) blended with a minimum, purely
/// cosmetic pacing floor — the bar can never reach 100% before the app has
/// actually finished getting ready.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  static const _minDurationMs = 1700;

  double _realProgress = 0;
  double _timeProgress = 0;
  bool _navigated = false;
  Timer? _paceTimer;
  final Stopwatch _stopwatch = Stopwatch()..start();

  double get _displayedProgress =>
      _realProgress < _timeProgress ? _realProgress : _timeProgress;

  @override
  void initState() {
    super.initState();
    // Loading screen alone may be shown in either orientation.
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _paceTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final t = (_stopwatch.elapsedMilliseconds / _minDurationMs).clamp(0.0, 1.0);
      if (mounted) setState(() => _timeProgress = t);
      _maybeAdvance();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _runRealLoading());
  }

  Future<void> _runRealLoading() async {
    final steps = <Future<void> Function()>[
      () => PrefsService.instance(),
      ...AppAssets.precacheList.map(
        (path) => () => precacheImage(AssetImage(path), context),
      ),
    ];

    final total = steps.length;
    for (var i = 0; i < total; i++) {
      try {
        await steps[i]();
      } catch (_) {
        // Never let a single bad asset block the whole app from starting.
      }
      final fraction = (i + 1) / total;
      if (mounted) setState(() => _realProgress = fraction);
    }
  }

  void _maybeAdvance() {
    if (_navigated) return;
    if (_realProgress >= 1.0 && _timeProgress >= 1.0) {
      _navigated = true;
      _paceTimer?.cancel();
      Future.delayed(const Duration(milliseconds: 180), () {
        if (!mounted) return;
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 500),
            pageBuilder: (_, _, _) => const HomeScreen(),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _paceTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepPurple,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final bg = isPortrait ? AppAssets.loadingVertical : AppAssets.loadingHorizontal;
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(bg, fit: BoxFit.cover),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.75),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isPortrait ? 36 : 90,
                      vertical: isPortrait ? 42 : 22,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LoadingDotsText(
                          style: TextStyle(
                            color: AppColors.goldBright,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            shadows: const [
                              Shadow(color: Colors.black87, blurRadius: 6),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        LoadingProgressBar(progress: _displayedProgress),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
