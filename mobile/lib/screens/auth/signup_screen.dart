import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import '../../widgets/recovery_key_dialog.dart';
import '../../widgets/ds.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pwd.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final recoveryKey = await ref.read(authServiceProvider).signUpWithEmail(
          email: _email.text,
          password: _pwd.text,
          displayName: _name.text.trim());
      if (mounted) await showRecoveryKeyDialog(context, recoveryKey);
      // Account is made and the key is saved: close every login / sign-up
      // page and let the app open. The loading cover stays up meanwhile, so
      // nobody is left staring at a form that looks like it did nothing.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _friendlyError(e);
          _busy = false;
        });
      }
    }
  }

  /// One tap: signs in, or creates the account the first time. A new account
  /// is then asked for a PIN (and shown its recovery key) before the app opens.
  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await ref.read(authServiceProvider).signInWithGoogle();
      if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        _form(context),
        if (_busy)
          Positioned.fill(
            child: AbsorbPointer(
              child: Container(
                color: Theme.of(context).scaffoldBackgroundColor
                    .withValues(alpha: 0.92),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 18),
                      Text('Setting up your secure account…',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: context.tk.t1)),
                      const SizedBox(height: 6),
                      Text('This takes a few seconds.',
                          style:
                              TextStyle(fontSize: 13, color: context.tk.t2)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _form(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AuthHeader(
                        title: 'Create account',
                        subtitle:
                            "Everything is encrypted on this phone before it's backed up.",
                        onBack: Navigator.canPop(context)
                            ? () => Navigator.pop(context)
                            : null,
                      ),
                      const SizedBox(height: 20),

                      // ── Tabs ───────────────────────────────────────
                      AuthTabs(
                        isLogin: false,
                        onLoginTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(height: 20),

                      // ── Fields ─────────────────────────────────────
                      AuthField(
                        controller: _name,
                        icon: Ph.user,
                        hint: 'Full name',
                        placeholder: 'Your name',
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => (v == null || v.trim().length < 2)
                            ? 'Enter your name'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      AuthField(
                        controller: _email,
                        icon: Ph.envelopeSimple,
                        hint: 'Email',
                        placeholder: 'you@email.com',
                        keyboardType: TextInputType.emailAddress,
                        validator: emailProblem,
                      ),
                      const SizedBox(height: 16),
                      AuthField(
                        controller: _pwd,
                        icon: Ph.lock,
                        hint: 'Password',
                        placeholder: 'Create a password',
                        obscure: true,
                        onChanged: (_) => setState(() {}),
                        validator: passwordProblem,
                      ),
                      AuthPasswordRules(_pwd.text),

                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        AuthError(_error!),
                      ],

                      const SizedBox(height: 20),
                      // ── Recovery-key notice ────────────────────────
                      AuthNote(
                        icon: Ph.key,
                        text: TextSpan(children: [
                          const TextSpan(text: "Next you'll get a "),
                          TextSpan(
                            text: 'Recovery Key',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: context.tk.t1),
                          ),
                          const TextSpan(
                              text: ". It's the only way back in if you "
                                  'forget your password.'),
                        ]),
                      ),

                      const SizedBox(height: 24),
                      AuthPrimaryButton(
                        label: 'Create account',
                        busyLabel: 'Creating account…',
                        busy: _busy,
                        onPressed: _submit,
                      ),

                      const SizedBox(height: 16),
                      const AuthOrDivider(),
                      const SizedBox(height: 16),
                      AuthGoogleButton(busy: _busy, onPressed: _google),

                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: AuthFooter(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _friendlyError(Object e) => authErrorText(e);
