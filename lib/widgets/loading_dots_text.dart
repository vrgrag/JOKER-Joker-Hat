import 'package:flutter/material.dart';

/// Renders "Loading" followed by an animated "." ".." "..." cycle.
class LoadingDotsText extends StatefulWidget {
  const LoadingDotsText({super.key, this.style, this.text = 'Loading'});

  final TextStyle? style;
  final String text;

  @override
  State<LoadingDotsText> createState() => _LoadingDotsTextState();
}

class _LoadingDotsTextState extends State<LoadingDotsText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final dotCount = 1 + (_controller.value * 3).floor().clamp(0, 3);
        return Text(
          '${widget.text}${'.' * dotCount}',
          style: widget.style,
        );
      },
    );
  }
}
