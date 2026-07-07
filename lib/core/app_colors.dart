import 'package:flutter/material.dart';

/// Shared palette pulled from the royal-stage / carnival art direction of the
/// bundled artwork so every hand-drawn UI element (pedestals, buttons, glows)
/// feels native to the illustrated backgrounds.
class AppColors {
  AppColors._();

  static const Color deepPurple = Color(0xFF1A0B2E);
  static const Color stageNavy = Color(0xFF160B2B);
  static const Color royalPurple = Color(0xFF3B1668);
  static const Color velvetRed = Color(0xFF8E1B2E);
  static const Color gold = Color(0xFFFFC94A);
  static const Color goldBright = Color(0xFFFFF1B8);
  static const Color goldDeep = Color(0xFFB8791C);
  static const Color emerald = Color(0xFF35D07F);
  static const Color danger = Color(0xFFFF4D5E);
  static const Color skyCyan = Color(0xFF43D8FF);
  static const Color magicPink = Color(0xFFE94FD8);

  static const LinearGradient goldButton = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [goldBright, gold, goldDeep],
  );

  static const LinearGradient stageVignette = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xCC0A0414), Color(0x330A0414), Color(0xCC0A0414)],
    stops: [0.0, 0.5, 1.0],
  );
}
