import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../services/auth_service.dart';

/// Turns any auth/sync failure into a message a person can act on. Unknown
/// errors keep their short code in brackets so a bug report says what broke
/// instead of just "something went wrong".
String authErrorText(Object e) {
  if (e is VaultPasswordMismatch) return e.toString();
  if (e is GoogleSignInException) {
    switch (e.code) {
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google sign-in is not set up for this build yet. '
            '[${e.code.name}]';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Could not open Google sign-in. Try again.';
      default:
        return "Couldn't sign in with Google. Please try again. "
            '[${e.code.name}]';
    }
  }
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email is already registered. Try logging in, or use '
            '"Forgot password?".';
      case 'weak-password':
        return 'Choose a stronger password.';
      case 'invalid-email':
        return 'That email looks invalid.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-not-found':
        return 'No account with that email.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'operation-not-allowed':
        return 'Email sign-up is switched off for this app. Please contact '
            'support. [operation-not-allowed]';
      case 'account-exists-with-different-credential':
        return 'This email already has an account with a different sign-in '
            'method. Log in with your email and password instead.';
      case 'requires-recent-login':
        return 'For security, log in again and retry.';
    }
    return 'Sign-in problem. Please try again. [${e.code}]';
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') {
      return "Couldn't save your account securely. Please try again, and "
          'contact support if it keeps happening. [permission-denied]';
    }
    if (e.code == 'unavailable') {
      return 'Network error. Check your connection and try again.';
    }
    return 'Something went wrong. Please try again. [${e.code}]';
  }
  final s = e.toString();
  if (s.toLowerCase().contains('network')) {
    return 'Network error. Check your connection and try again.';
  }
  return 'Something went wrong. Please try again. '
      '[${e.runtimeType}]';
}

const _commonDomains = [
  'gmail.com', 'yahoo.com', 'yahoo.in', 'yahoo.co.in', 'outlook.com',
  'hotmail.com', 'live.com', 'icloud.com', 'rediffmail.com', 'proton.me',
  'protonmail.com',
];

int _distance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = <int>[i];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final v = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost]
          .reduce((x, y) => x < y ? x : y);
      cur.add(v);
    }
    prev = cur;
  }
  return prev.last;
}

/// If the email's domain looks like a typo of a popular one (gnail.con,
/// gmial.com, yaho.com…) returns the corrected full address, else null.
String? emailTypoFix(String email) {
  final e = email.trim().toLowerCase();
  final at = e.lastIndexOf('@');
  if (at < 1 || at == e.length - 1) return null;
  final local = e.substring(0, at), domain = e.substring(at + 1);
  if (_commonDomains.contains(domain)) return null;
  String? best;
  var bestD = 3;
  for (final d in _commonDomains) {
    final dist = _distance(domain, d);
    if (dist < bestD) {
      bestD = dist;
      best = d;
    }
  }
  if (best != null && bestD <= 2) return '$local@$best';
  // Mistyped ending only: foo.con / foo.cmo / foo.vom -> foo.com
  final m = RegExp(r'\.(con|cmo|vom|ocm|xom)$').firstMatch(domain);
  if (m != null) {
    return '$local@${domain.substring(0, m.start)}.com';
  }
  return null;
}

/// Form validator for email fields: format check + typo hint.
String? emailProblem(String? v) {
  final s = (v ?? '').trim();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(s)) {
    return 'Enter a valid email';
  }
  final fix = emailTypoFix(s);
  return fix == null ? null : 'Did you mean $fix?';
}
