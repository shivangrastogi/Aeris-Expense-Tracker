import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/ds.dart';
import '../../widgets/pin_pad.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import 'pin_setup_screen.dart';

/// "Erase and start fresh" confirmation for a Google account (no password to
/// type: Google asks it to confirm right after).
Future<bool> confirmEraseGoogle(BuildContext context) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Start fresh?'),
      content: const Text(
        'Without your PIN or recovery key, your encrypted transactions cannot '
        'be opened by anyone, including us. You can erase them and start with '
        'an empty, new vault and a new PIN. This cannot be undone. Google will '
        'ask you to confirm it is you.',
        style: TextStyle(fontSize: 13),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel')),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(d).colorScheme.error),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Erase and start fresh')),
      ],
    ),
  );
  return go == true;
}

/// Number-pad unlock for a Google account whose vault is locked by a PIN
/// (a new phone, a reinstall, or a cleared key). Forgot it? The recovery key
/// opens the vault and the person picks a new PIN; lost both → start fresh.
class PinUnlockScreen extends ConsumerStatefulWidget {
  final String uid;
  final VoidCallback onUnlocked;
  const PinUnlockScreen({super.key, required this.uid, required this.onUnlocked});

  @override
  ConsumerState<PinUnlockScreen> createState() => _PinUnlockScreenState();
}

class _PinUnlockScreenState extends ConsumerState<PinUnlockScreen> {
  String _entry = '';
  bool _busy = false;
  int _shake = 0;
  int _fails = 0;
  DateTime? _lockedUntil;
  String? _error;

  void _digit(String d) {
    if (_busy || _entry.length >= pinLength) return;
    final until = _lockedUntil;
    if (until != null && DateTime.now().isBefore(until)) {
      final s = until.difference(DateTime.now()).inSeconds + 1;
      setState(() =>
          _error = 'Too many tries. Wait ${s}s, or use your recovery key.');
      return;
    }
    setState(() {
      _entry += d;
      _error = null;
    });
    if (_entry.length == pinLength) _unlock();
  }

  void _back() {
    if (_busy || _entry.isEmpty) return;
    setState(() => _entry = _entry.substring(0, _entry.length - 1));
  }

  Future<void> _unlock() async {
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).unlockWithPassword(widget.uid, _entry);
      widget.onUnlocked();
    } on VaultPasswordMismatch {
      HapticFeedback.mediumImpact();
      _fails++;
      // Slow guessing down on this phone: 30 s after 5 misses, doubling.
      if (_fails >= 5) {
        final secs = 30 * (1 << (_fails - 5).clamp(0, 6));
        _lockedUntil = DateTime.now().add(Duration(seconds: secs));
      }
      if (mounted) {
        setState(() {
          _error = _fails >= 3
              ? "That PIN doesn't open your data. Forgot it? Use your "
                  'recovery key below.'
              : "That PIN doesn't open your data.";
          _entry = '';
          _shake++;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorText(e);
          _entry = '';
          _shake++;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Recovery key opens the vault; then a new PIN replaces the forgotten one.
  Future<void> _forgot() async {
    final ctrl = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Use your recovery key'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
              labelText: 'Recovery key', hintText: 'XXXX-XXXX-XXXX-…'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(d, ctrl.text.trim()),
              child: const Text('Continue')),
        ],
      ),
    );
    ctrl.dispose();
    if (key == null || key.isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    try {
      await auth.unlockWithRecoveryKey(widget.uid, key);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is VaultPasswordMismatch
              ? "That recovery key doesn't match. Check it and try again."
              : authErrorText(e);
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (ctx) => PinSetupScreen(
        title: 'Choose a new PIN',
        subtitle: 'Your data is open. Set a new PIN for next time.',
        onSubmit: (secret, kind) async {
          await auth.replaceVaultSecret(widget.uid, secret, kind: kind);
          if (ctx.mounted) Navigator.of(ctx).pop();
        },
      ),
    ));
    if (mounted) widget.onUnlocked();
  }

  Future<void> _startFresh() async {
    if (!await confirmEraseGoogle(context)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).startFreshGoogle();
      widget.onUnlocked();
    } catch (e) {
      if (mounted) setState(() => _error = authErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Column(children: [
            const Spacer(),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: tk.accSoft, borderRadius: BorderRadius.circular(18)),
              child: Icon(Ph.lockKey, size: 28, color: tk.acc),
            ),
            const SizedBox(height: 18),
            Text('Enter your PIN',
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: tk.t1)),
            const SizedBox(height: 8),
            Text('Your transactions are end-to-end encrypted.',
                textAlign: TextAlign.center,
                style: Ts.bodyS.copyWith(color: tk.t2)),
            const SizedBox(height: 28),
            PinDots(filled: _entry.length, shake: _shake),
            SizedBox(
              height: 48,
              child: Center(
                child: _busy
                    ? const RisingLoader()
                    : _error == null
                        ? null
                        : Text(_error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tk.bad)),
              ),
            ),
            PinPad(onDigit: _digit, onBackspace: _back, enabled: !_busy),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy ? null : _forgot,
              child: const Text('Forgot PIN? Use recovery key'),
            ),
            TextButton(
              onPressed: _busy ? null : _startFresh,
              style: TextButton.styleFrom(foregroundColor: tk.t2),
              child: const Text('Lost it? Erase data and start fresh'),
            ),
            TextButton(
              onPressed:
                  _busy ? null : () => ref.read(authServiceProvider).signOut(),
              style: TextButton.styleFrom(foregroundColor: tk.t2),
              child: const Text('Use a different account'),
            ),
            const Spacer(),
            const AuthFooter(),
          ]),
        ),
      ),
    );
  }
}
