import 'package:flutter/material.dart';

import '../utils/motion.dart';
import '../core/tokens.dart';

/// Fades and lifts its child into place, once, when the app is freshly opened.
/// After that (tab switches, rebuilds, coming back) it does nothing, so the
/// app feels instant rather than busy.
class IntroRise extends StatefulWidget {
  final int index;
  final Widget child;
  const IntroRise({super.key, required this.index, required this.child});

  @override
  State<IntroRise> createState() => _IntroRiseState();
}

class _IntroRiseState extends State<IntroRise>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;
  late final bool _play = Intro.active;

  @override
  void initState() {
    super.initState();
    if (_play) {
      _c = AnimationController(
          vsync: this, duration: const Duration(milliseconds: 420));
      Future.delayed(Duration(milliseconds: 60 * widget.index.clamp(0, 6)), () {
        if (mounted) _c?.forward();
      });
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) {
        final v = Curves.easeOutCubic.transform(c.value);
        return Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child),
        );
      },
    );
  }
}
