import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../screens/auth/auth_widgets.dart' show passwordProblem;
import 'ds.dart';

/// Bank-app style PIN entry: a row of dots and a 3×4 number pad.

const pinLength = 6;

/// What's wrong with a new 6-digit PIN, or null. Blocks the guesses that
/// come first: repeats (111111) and runs (123456, 654321).
String? pinProblem(String pin) {
  if (pin.length != pinLength) return 'Use $pinLength digits';
  if (RegExp(r'^(\d)\1+$').hasMatch(pin)) return 'Too easy to guess — avoid repeats';
  const up = '0123456789', down = '9876543210';
  if (up.contains(pin) || down.contains(pin)) {
    return 'Too easy to guess — avoid 123456';
  }
  return null;
}

/// A PIN is exactly [pinLength] digits; anything else is a passphrase.
String secretKindOf(String secret) =>
    RegExp(r'^\d{6}$').hasMatch(secret) ? 'pin' : 'passphrase';

/// For the "change PIN" dialog: a good 6-digit PIN, or a good passphrase.
String? vaultSecretProblem(String? v) {
  final s = v ?? '';
  if (RegExp(r'^\d+$').hasMatch(s) && s.length <= pinLength) {
    return pinProblem(s);
  }
  return passwordProblem(s);
}

/// The dots above the pad. Shakes when [shake] changes (a wrong PIN).
class PinDots extends StatefulWidget {
  final int filled;
  final int shake;
  const PinDots({super.key, required this.filled, this.shake = 0});

  @override
  State<PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<PinDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(PinDots old) {
    super.didUpdateWidget(old);
    if (widget.shake != old.shake) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Semantics(
      label: '${widget.filled} of $pinLength digits entered',
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final t = _c.value;
          final dx = t == 0 ? 0.0 : 12 * (1 - t) * (t * 28 % 2 < 1 ? 1 : -1);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < pinLength; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                margin: const EdgeInsets.symmetric(horizontal: 9),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < widget.filled ? tk.acc : Colors.transparent,
                  border: Border.all(
                      color: i < widget.filled ? tk.acc : tk.t3, width: 1.6),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The number pad. Calls [onDigit] / [onBackspace]; [enabled] false greys it
/// out while something is being checked.
class PinPad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool enabled;
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    Widget key(Widget child, VoidCallback? onTap, String label) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              child: Material(
                color: onTap == null ? Colors.transparent : tk.sunken,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled && onTap != null
                      ? () {
                          HapticFeedback.selectionClick();
                          onTap();
                        }
                      : null,
                  child: SizedBox(height: 64, child: Center(child: child)),
                ),
              ),
            ),
          ),
        );

    Widget digit(String d) => key(
        Text(d,
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w500, color: tk.t1)),
        () => onDigit(d),
        d);

    Widget row(List<String> ds) => Row(children: [for (final d in ds) digit(d)]);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        row(['1', '2', '3']),
        row(['4', '5', '6']),
        row(['7', '8', '9']),
        Row(children: [
          const Expanded(child: SizedBox(height: 74)),
          digit('0'),
          key(Icon(Ph.backspace, size: 24, color: tk.t1), onBackspace,
              'Delete'),
        ]),
      ]),
    );
  }
}
