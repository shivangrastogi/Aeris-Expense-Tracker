import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/analytics_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budgets_provider.dart';
import '../../providers/transactions_provider.dart';
import '../home/root_shell.dart';
import '../splash_screen.dart';
import '../../core/theme.dart';
import '../../widgets/ds.dart';
import '../../widgets/recovery_key_dialog.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import 'pin_setup_screen.dart';
import 'pin_unlock_screen.dart';

/// Sits between auth and the app: ensures the end-to-end encryption vault is
/// unlocked before any encrypted data is shown. On a fresh login/signup the
/// DEK is already in memory; on app restart it's restored from secure storage;
/// only if neither works do we ask the user to unlock.
class KeyGate extends ConsumerStatefulWidget {
  final String uid;
  const KeyGate({super.key, required this.uid});

  @override
  ConsumerState<KeyGate> createState() => _KeyGateState();
}

/// What the gate decided: open the app, ask for the PIN/password, or (a brand
/// new Google account) let the person create their PIN first.
enum _Gate { open, unlock, setup }

class _KeyGateState extends ConsumerState<KeyGate> {
  late Future<_Gate> _boot;

  @override
  void initState() {
    super.initState();
    _boot = _runBoot();
  }

  /// Unlock the vault, then PRELOAD the dashboard's data while the splash is
  /// still showing — so when the splash hands off, the Home screen paints
  /// already populated instead of flashing skeletons. The splash holds for a
  /// short minimum only so the "A.E.R.I.S" word finishes typing (~0.6s);
  /// real work (unlock + decrypt) is what normally decides how long it shows.
  Future<_Gate> _runBoot(
      {Duration minSplash = Duration.zero}) async {
    final unlocked =
        await ref.read(authServiceProvider).ensureUnlocked(widget.uid);
    // A new Google account has no vault yet: it must make a PIN before the
    // app opens, or nothing it saves would be encrypted.
    if (unlocked &&
        await ref.read(authServiceProvider).needsVaultSetup(widget.uid)) {
      return _Gate.setup;
    }
    // The profile (salary, photo) is encrypted: reload it now the vault is
    // open, in case it was first read while still locked.
    if (unlocked) ref.invalidate(userProfileProvider);
    final auth = ref.read(authServiceProvider);
    final fresh = auth.freshSignup;
    auth.freshSignup = false;
    if (unlocked && !fresh) {
      // Start loading the dashboard's data, but do NOT wait for it: Home
      // opens at once and fills in (skeletons show for a moment).
      ref.read(transactionsStreamProvider);
      ref.read(analyticsProvider);
      ref.read(budgetsStreamProvider);
    }
    return unlocked ? _Gate.open : _Gate.unlock;
  }

  Future<void> _createVault(String secret, String kind) async {
    final key = await ref
        .read(authServiceProvider)
        .createVaultWithSecret(secret, kind: kind);
    if (mounted) await showRecoveryKeyDialog(context, key);
    ref.invalidate(userProfileProvider);
    _retry();
  }

  // After a manual unlock, skip the long splash hold — go straight in.
  void _retry() => setState(() {
        _boot = _runBoot(minSplash: Duration.zero);
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Gate>(
      future: _boot,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SplashScreen();
        }
        switch (snap.data) {
          case _Gate.open:
            return const RootShell();
          case _Gate.setup:
            return PinSetupScreen(onSubmit: _createVault);
          default:
            return _UnlockScreen(uid: widget.uid, onUnlocked: _retry);
        }
      },
    );
  }
}

class _UnlockScreen extends ConsumerStatefulWidget {
  final String uid;
  final VoidCallback onUnlocked;
  const _UnlockScreen({required this.uid, required this.onUnlocked});

  @override
  ConsumerState<_UnlockScreen> createState() => _UnlockScreenState();
}

/// Shown only when the vault could not be opened by the login itself:
///  • the password was reset by email (the vault is still locked with the OLD
///    password) → we already have the password they just typed, so we ask for
///    the RECOVERY KEY only, once;
///  • the phone lost its saved key while still signed in → ask for the
///    password.
/// Normal login/sign-up never reaches this screen.
class _UnlockScreenState extends ConsumerState<_UnlockScreen> {
  final _field = TextEditingController();
  bool _busy = false;
  String? _error;

  /// True when the password is already known (just typed at login).
  bool get _recoveryOnly =>
      ref.read(authServiceProvider).pendingLoginPassword != null;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final text = _field.text.trim();
    if (text.isEmpty) {
      setState(() => _error =
          _recoveryOnly ? 'Enter your recovery key.' : 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    try {
      if (_recoveryOnly) {
        await auth.restoreWithRecovery(uid: widget.uid, recoveryKey: text);
      } else {
        await auth.unlockWithPassword(widget.uid, text);
      }
      widget.onUnlocked();
    } catch (e) {
      setState(() => _error = _recoveryOnly
          ? "That recovery key doesn't match. Check it and try again."
          : "That password doesn't open your data. If you reset it by email, "
              'use "Use recovery key" below.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Password-mode fallback: recovery key + a new password.
  Future<void> _useRecovery() async {
    final recovery = TextEditingController();
    final newPwd = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Restore with recovery key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: recovery,
              decoration: const InputDecoration(
                  labelText: 'Recovery key', hintText: 'XXXX-XXXX-…'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: newPwd,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Your current password'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).restoreWithRecovery(
            uid: widget.uid,
            recoveryKey: recovery.text,
            newPassword: newPwd.text,
          );
      widget.onUnlocked();
    } catch (e) {
      setState(() => _error = authErrorText(e));
    } finally {
      recovery.dispose();
      newPwd.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Both password and recovery key lost: erase the encrypted data and begin
  /// again. Always confirmed, and always re-checks the login password.
  Future<void> _startFresh() async {
    final auth = ref.read(authServiceProvider);
    if (auth.isGoogleOnly) {
      // No login password here: Google confirms it is the owner instead.
      if (!await confirmEraseGoogle(context)) return;
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await auth.startFreshGoogle();
        widget.onUnlocked();
      } catch (e) {
        setState(() => _error = authErrorText(e));
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    final pwdCtrl = TextEditingController(text: auth.pendingLoginPassword ?? '');
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Start fresh?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Without your password or recovery key, your encrypted '
              'transactions cannot be opened by anyone, including us. You can '
              'erase them and start with an empty, new vault. This cannot be '
              'undone.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Your login password'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Erase and start fresh')),
        ],
      ),
    );
    final pwd = pwdCtrl.text;
    pwdCtrl.dispose();
    if (go != true || pwd.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key = await auth.startFresh(pwd);
      if (mounted) await showRecoveryKeyDialog(context, key);
      widget.onUnlocked();
    } catch (e) {
      setState(() => _error = authErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  late final Future<String?> _kindFuture;

  @override
  void initState() {
    super.initState();
    _kindFuture = ref.read(authServiceProvider).isGoogleOnly
        ? ref.read(authServiceProvider).vaultSecretKind(widget.uid)
        : Future.value(null);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.read(authServiceProvider).isGoogleOnly) {
      return _passwordScreen(context);
    }
    // Google account: a PIN gets the number pad; a passphrase (or an older
    // password vault) gets the text field below.
    return FutureBuilder<String?>(
      future: _kindFuture,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const SplashScreen();
        }
        return s.data == 'pin'
            ? PinUnlockScreen(uid: widget.uid, onUnlocked: widget.onUnlocked)
            : _passwordScreen(context);
      },
    );
  }

  Widget _passwordScreen(BuildContext context) {
    final tk = context.tk;
    final recoveryOnly = _recoveryOnly;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 32),
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                            color: tk.accSoft,
                            borderRadius: BorderRadius.circular(18)),
                        child: Icon(recoveryOnly ? Ph.key : Ph.lockKey,
                            size: 30, color: tk.acc),
                      ),
                      const SizedBox(height: 20),
                      AuthHeader(
                        title: recoveryOnly
                            ? 'Enter your recovery key'
                            : 'Unlock your data',
                        subtitle: recoveryOnly
                            ? 'You reset your password, so your encrypted '
                                'data needs your recovery key once to '
                                'reconnect. After this you only log in '
                                'with your new password.'
                            : 'Your transactions are end-to-end encrypted. '
                                'Enter your password to unlock them on this '
                                'phone.',
                      ),
                      const SizedBox(height: 24),
                      Text(recoveryOnly ? 'Recovery key' : 'Password',
                          style: Ts.label.copyWith(color: tk.t2)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _field,
                        obscureText: !recoveryOnly,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: recoveryOnly
                            ? TextCapitalization.characters
                            : TextCapitalization.none,
                        style: TextStyle(fontSize: 15, color: tk.t1),
                        decoration: InputDecoration(
                          hintText:
                              recoveryOnly ? 'XXXX-XXXX-XXXX-…' : 'Your password',
                          errorText: _error == null ? null : ' ',
                          errorStyle: const TextStyle(height: 0, fontSize: 0),
                        ),
                        onSubmitted: (_) => _unlock(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        AuthError(_error!),
                      ],
                    ],
                  ),
                ),
              ),
              AuthPrimaryButton(
                label: 'Unlock',
                busyLabel: 'Unlocking…',
                busy: _busy,
                onPressed: _unlock,
              ),
              const SizedBox(height: 8),
              if (!recoveryOnly)
                TextButton(
                  onPressed: _busy ? null : _useRecovery,
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('Forgot password? Use recovery key'),
                ),
              TextButton(
                onPressed: _busy ? null : _startFresh,
                style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: tk.t2),
                child: const Text("Lost it? Erase data and start fresh"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
