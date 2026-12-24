import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../core/tokens.dart';
import '../../widgets/ds.dart';
import '../../widgets/pin_pad.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';

/// "Create your PIN" — shown to a Google account the first time (and again
/// after a forgotten PIN is reset with the recovery key). Enter, confirm,
/// done; or switch to a longer passphrase. [onSubmit] receives the secret and
/// its kind ('pin' | 'passphrase') and should do the actual vault work.
class PinSetupScreen extends StatefulWidget {
  final Future<void> Function(String secret, String kind) onSubmit;
  final String title;
  final String subtitle;
  const PinSetupScreen({
    super.key,
    required this.onSubmit,
    this.title = 'Create your PIN',
    this.subtitle = 'This PIN locks your data. You\'ll enter it on a new '
        'phone or after reinstalling AERIS.',
  });

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String _first = '';
  String _entry = '';
  bool _confirming = false;
  bool _passphrase = false;
  bool _busy = false;
  int _shake = 0;
  String? _error;

  final _form = GlobalKey<FormState>();
  final _pass = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _pass.dispose();
    _again.dispose();
    super.dispose();
  }

  void _digit(String d) {
    if (_busy || _entry.length >= pinLength) return;
    setState(() {
      _entry += d;
      _error = null;
    });
    if (_entry.length == pinLength) _complete();
  }

  void _back() {
    if (_busy || _entry.isEmpty) return;
    setState(() => _entry = _entry.substring(0, _entry.length - 1));
  }

  Future<void> _complete() async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) return;
    if (!_confirming) {
      final bad = pinProblem(_entry);
      if (bad != null) {
        HapticFeedback.mediumImpact();
        setState(() {
          _error = bad;
          _entry = '';
          _shake++;
        });
        return;
      }
      setState(() {
        _first = _entry;
        _entry = '';
        _confirming = true;
      });
      return;
    }
    if (_entry != _first) {
      HapticFeedback.mediumImpact();
      setState(() {
        _error = "Those PINs don't match. Start again.";
        _entry = '';
        _first = '';
        _confirming = false;
        _shake++;
      });
      return;
    }
    await _submit(_entry, 'pin');
  }

  Future<void> _submit(String secret, String kind) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(secret, kind);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = authErrorText(e);
          _busy = false;
          _entry = '';
          _first = '';
          _confirming = false;
          _shake++;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: _passphrase ? _passphraseForm(tk) : _pinForm(tk),
        ),
      ),
    );
  }

  Widget _pinForm(AerisTokens tk) {
    return Column(children: [
      const Spacer(),
      Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
            color: tk.accSoft, borderRadius: BorderRadius.circular(18)),
        child: Icon(Ph.lockKey, size: 28, color: tk.acc),
      ),
      const SizedBox(height: 18),
      Text(_confirming ? 'Confirm your PIN' : widget.title,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: tk.t1)),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
            _confirming
                ? 'Enter the same $pinLength digits once more.'
                : widget.subtitle,
            textAlign: TextAlign.center,
            style: Ts.bodyS.copyWith(color: tk.t2)),
      ),
      const SizedBox(height: 28),
      PinDots(filled: _entry.length, shake: _shake),
      SizedBox(
        height: 40,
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
        onPressed: _busy
            ? null
            : () => setState(() {
                  _passphrase = true;
                  _error = null;
                }),
        child: const Text('Use a longer passphrase instead'),
      ),
      const Spacer(),
      const AuthFooter(),
    ]);
  }

  Widget _passphraseForm(AerisTokens tk) {
    return Form(
      key: _form,
      child: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AuthHeader(
                title: 'Create a passphrase',
                subtitle: 'Stronger than a PIN. It locks your data and is '
                    'asked on a new phone.',
                onBack: _busy ? null : () => setState(() => _passphrase = false),
              ),
              const SizedBox(height: 24),
              AuthField(
                controller: _pass,
                icon: Ph.lockKey,
                hint: 'Passphrase',
                obscure: true,
                onChanged: (_) => setState(() {}),
                validator: passwordProblem,
              ),
              AuthPasswordRules(_pass.text),
              const SizedBox(height: 14),
              AuthField(
                controller: _again,
                icon: Ph.lockKey,
                hint: 'Passphrase again',
                obscure: true,
                validator: (v) =>
                    v != _pass.text ? "The passphrases don't match" : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                AuthError(_error!),
              ],
            ]),
          ),
        ),
        AuthPrimaryButton(
          label: 'Continue',
          busyLabel: 'Securing your data…',
          busy: _busy,
          onPressed: () {
            if (_form.currentState?.validate() ?? false) {
              _submit(_pass.text, 'passphrase');
            }
          },
        ),
        const SizedBox(height: 8),
        const AuthFooter(),
      ]),
    );
  }
}
