import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../core/tokens.dart';
import '../providers/gamification_provider.dart';
import 'aeris_avatar.dart';

/// The user's own avatar: the skin they picked, gently animated, and its mood
/// follows their month (over budget = worried, saving = excited). Use this
/// wherever a person or a friendly face belongs, so the app feels like theirs.
class MyAvatar extends ConsumerWidget {
  final double size;

  /// Draw a soft round backdrop (for small, in-line placements).
  final bool circle;
  final bool animate;
  const MyAvatar(
      {super.key, this.size = 48, this.circle = true, this.animate = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(avatarStatusProvider);
    final face = AerisAvatar(
      skin: a.skin,
      stage: a.stage,
      mood: a.mood,
      size: circle ? size * 0.9 : size,
      glow: !circle,
      // Plays when the app opens, then holds still.
      animate: animate && Intro.active,
      playFor: const Duration(seconds: 4),
    );
    if (!circle) return SizedBox(width: size, height: size, child: face);
    return Semantics(
      label: 'Your avatar',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration:
            BoxDecoration(shape: BoxShape.circle, color: context.tk.accSoft),
        child: ClipOval(child: face),
      ),
    );
  }
}
