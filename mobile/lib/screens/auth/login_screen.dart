import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/routes.dart';
import '../../widgets/brand_mark.dart';
import '../../providers/auth_provider.dart';
import 'auth_errors.dart';
import 'auth_widgets.dart';
import '../../widgets/aeris_toast.dart';
import '../../core/theme.dart';
import '../../widgets/ds.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pwd = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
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
      await ref.read(authServiceProvider).signInWithEmail(
            email: _email.text,
            password: _pwd.text,
          );
    } catch (e) {
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Google sign-in: signs in, or quietly creates the account the first time.
  /// The app then asks a new account for a PIN before it opens.
  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
    } catch (e) {
      if (mounted) setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final ctrl = TextEditingController(text: _email.text.trim());
    String? problem;
    String? fix;
    // Checked inside the dialog, so a typo is explained next to the field
    // instead of the dialog just closing.
    final email = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setD) => AlertDialog(
          title: const Text('Reset password',
              style: TextStyle(fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "We'll email you a link to set a new password. After "
                'resetting, log in with the new password and enter your '
                'Recovery Key once to reopen your encrypted data.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => setD(() {
                  problem = null;
                  fix = null;
                }),
                decoration: InputDecoration(
                  labelText: 'Email',
                  prefixIcon: const Icon(Ph.envelopeSimple),
                  errorText: problem,
                  errorMaxLines: 2,
                ),
              ),
              if (fix != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setD(() {
                      ctrl.text = fix!;
                      problem = null;
                      fix = null;
                    }),
                    child: Text('Use $fix'),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(d),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final v = ctrl.text.trim();
                final bad = emailProblem(v);
                if (bad != null) {
                  setD(() {
                    problem = bad;
                    fix = emailTypoFix(v);
                  });
                  return;
                }
                Navigator.pop(d, v);
              },
              child: const Text('Send link'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (email == null || email.isEmpty) return;
    try {
      await ref.read(authServiceProvider).sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showToast(
          SnackBar(
            duration: const Duration(seconds: 7),
            content: Text('If $email has an account, a reset link is on its '
                'way. Check your Spam folder too.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showToast(SnackBar(content: Text(_friendlyError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
                      const SizedBox(height: 8),
                      // ── Brand ──────────────────────────────────────
                      const AerisBrandMark(size: 40),
                      const SizedBox(height: 24),
                      const AuthHeader(
                        title: 'Welcome back',
                        subtitle:
                            'Your password also unlocks your encrypted data.',
                      ),
                      const SizedBox(height: 24),

                      // ── Tabs ───────────────────────────────────────
                      AuthTabs(
                        isLogin: true,
                        onSignupTap: () =>
                            Navigator.pushNamed(context, AppRoutes.signup),
                      ),
                      const SizedBox(height: 20),

                      // ── Fields ─────────────────────────────────────
                      AuthField(
                        controller: _email,
                        icon: Ph.envelopeSimple,
                        hint: 'Email',
                        placeholder: 'you@email.com',
                        keyboardType: TextInputType.emailAddress,
                        validator: emailProblem,
                      ),
                      const SizedBox(height: 12),
                      AuthField(
                        controller: _pwd,
                        icon: Ph.lock,
                        hint: 'Password',
                        placeholder: 'Your password',
                        obscure: true,
                        validator: (v) => (v == null || v.length < 6)
                            ? 'Min 6 characters'
                            : null,
                      ),

                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _forgotPassword,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text('Forgot password?',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: context.tk.acc)),
                        ),
                      ),

                      if (_error != null) ...[
                        const SizedBox(height: 4),
                        AuthError(_error!),
                      ],

                      const SizedBox(height: 18),
                      AuthPrimaryButton(
                        label: 'Log in',
                        busyLabel: 'Unlocking vault…',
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
