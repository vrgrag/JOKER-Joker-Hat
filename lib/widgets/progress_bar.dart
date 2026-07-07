import 'package:flutter/material.dart';

import '../core/app_colors.dart';

/// A left-to-right filling progress bar with a gold gradient fill and a
/// subtle shimmering edge highlight, matching the carnival art direction.
class LoadingProgressBar extends StatelessWidget {
  const LoadingProgressBar({super.key, required this.progress, this.height = 18});

  /// 0..1
  final double progress;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.55), width: 1.5),
          ),
          padding: const EdgeInsets.all(2.5),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: clamped,
              child: Container(
                decoration: BoxDecoration(
                  gradient: AppColors.goldButton,
                  borderRadius: BorderRadius.circular(height / 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.7),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
