import 'package:flutter/material.dart';

import '../core/app_colors.dart';

/// A carnival-styled gold button with a subtle press animation. Used for the
/// primary calls to action across the menu and overlays.
class FancyButton extends StatefulWidget {
  const FancyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.width,
    this.height = 62,
    this.fontSize = 22,
    this.filled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;
  final double height;
  final double fontSize;

  /// When false, renders as a lighter outline / ghost variant (used for
  /// secondary actions like Privacy Policy / Support).
  final bool filled;

  @override
  State<FancyButton> createState() => _FancyButtonState();
}

class _FancyButtonState extends State<FancyButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapCancel: disabled ? null : () => setState(() => _pressed = false),
      onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: AnimatedOpacity(
          opacity: disabled ? 0.5 : 1,
          duration: const Duration(milliseconds: 150),
          child: Container(
            width: widget.width,
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 26),
            decoration: widget.filled
                ? BoxDecoration(
                    gradient: AppColors.goldButton,
                    borderRadius: BorderRadius.circular(widget.height / 2),
                    border: Border.all(color: AppColors.goldDeep, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                      BoxShadow(
                        color: AppColors.gold.withValues(alpha: 0.5),
                        blurRadius: 18,
                        spreadRadius: -4,
                      ),
                    ],
                  )
                : BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(widget.height / 2),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.6),
                      width: 1.4,
                    ),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: widget.fontSize + 2,
                    color: widget.filled ? AppColors.deepPurple : AppColors.gold,
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: widget.filled ? AppColors.deepPurple : AppColors.goldBright,
                      shadows: widget.filled
                          ? [
                              const Shadow(
                                color: Colors.white38,
                                offset: Offset(0, 0.5),
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
