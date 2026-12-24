import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';
import 'card_dues.dart';
import 'category_rules.dart';
import 'crypto_service.dart';
import 'firestore_service.dart';
import 'key_vault.dart';
import 'sms_import_service.dart';
import 'sms_templates.dart';
import 'sync_outbox.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  // Tracks an in-progress unlock so ensureUnlocked can wait for it instead
  // of racing to the manual-password screen on fresh logins.
  Completer<void>? _unlockCompleter;

  /// The password the user just typed to sign in, kept in memory only when it
  /// did NOT open the vault (it was reset by email, so the vault is still
  /// wrapped under the old one). The unlock screen then asks for the recovery
  /// key only, never for the password a second time.
  String? _pendingPassword;
  String? get pendingLoginPassword => _pendingPassword;

  /// True from the start of a sign-up until the app opens: a brand-new account
  /// has nothing to load, so the splash must not wait for data.
  bool freshSignup = false;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sends a Firebase password-reset email. Note: this only resets the login
  /// password — the encrypted vault still needs the recovery key to unlock.
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Creates the account AND bootstraps end-to-end encryption keys.
  /// Returns the one-time **recovery key** the UI must show the user once.
  Future<String> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final completer = Completer<void>();
    completer.future.ignore();
    _unlockCompleter = completer;
    freshSignup = true;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      final user = cred.user!;
      await user.updateDisplayName(displayName);
      final recoveryKey = await _bootstrapKeys(user.uid, password);
      if (!completer.isCompleted) completer.complete();
      final profile = UserProfile(
        uid: user.uid,
        email: email.trim(),
        displayName: displayName,
        createdAt: DateTime.now(),
      );
      await _db
          .collection('users')
          .doc(user.uid)
          .set(await _profileDoc(profile, deleteLegacy: false));
      return recoveryKey;
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e, StackTrace.current);
      }
      freshSignup = false;
      // Don't leave a half-made account behind (a login but no keys or
      // profile): remove it so the user can simply try again with the same
      // email instead of hitting "email already in use".
      final half = _auth.currentUser;
      if (half != null) {
        try {
          await FirestoreService.instance.deleteAllUserData(half.uid);
        } catch (_) {}
        try {
          await half.delete();
        } catch (_) {
          await _auth.signOut();
        }
        await signOutLocalOnly(half.uid);
      }
      rethrow;
    }
  }

  /// Builds the Firestore profile map with `monthlyIncome` encrypted into an
  /// `incomeEnc` blob (it's financial data). Other fields stay plaintext —
  /// email/displayName already live in Firebase Auth.
  Future<Map<String, dynamic>> _profileDoc(UserProfile p,
      {required bool deleteLegacy}) async {
    final m = p.toMap();
    final dek = KeyVault.instance.dek;
    if (dek == null) {
      // Vault locked: never write income or the photo in the clear — leave
      // them out (a merge write keeps whatever encrypted copy is stored).
      m.remove('monthlyIncome');
      m.remove('photoUrl');
      return m;
    }
    m.remove('monthlyIncome');
    m['incomeEnc'] = await CryptoService.instance
        .encryptJson({'income': p.monthlyIncome}, dek);
    if (deleteLegacy) m['monthlyIncome'] = FieldValue.delete();

    // Profile picture — encrypt the image BYTES (never a clear URL or the raw
    // image). Stored as a `photoEnc` blob, just like income. If photoBytes is
    // null and the user didn't explicitly clear it, leave photoEnc untouched so
    // a name-only edit (merge write) keeps the existing picture.
    m.remove('photoUrl');
    if (p.photoBytes != null) {
      m['photoEnc'] =
          await CryptoService.instance.encryptBytes(p.photoBytes!, dek);
      if (deleteLegacy) m['photoUrl'] = FieldValue.delete();
    } else if (p.photoCleared) {
      m['photoEnc'] = FieldValue.delete();
      m['photoUrl'] = FieldValue.delete();
    }
    return m;
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final completer = Completer<void>();
    completer.future.ignore();
    _unlockCompleter = completer;
    _pendingPassword = null;
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      try {
        await unlockWithPassword(cred.user!.uid, password);
      } on VaultPasswordMismatch {
        // The login password was reset by email, so it no longer opens the
        // vault. Being signed in is fine: the unlock screen asks for the
        // recovery key once and re-locks the vault with this password.
        _pendingPassword = password;
      }
      if (!completer.isCompleted) completer.complete();
      return cred;
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e, StackTrace.current);
      }
      rethrow;
    }
  }

  // ── Google sign-in ─────────────────────────────────────────
  // A Google account has no password to lock the vault with, so the user makes
  // a PIN (or passphrase) once. It plays the role the password plays for email
  // accounts: it wraps the data key, and a recovery key is the way back.

  /// The web OAuth client of this Firebase project (from google-services.json).
  static const _googleServerClientId =
      '350601698623-3a00t3n4thiseso2f2b31ccupm6rcjmp.apps.googleusercontent.com';
  static bool _googleReady = false;

  /// Signed in with Google and nothing else: there is no login password, so
  /// the vault PIN is the only everyday secret.
  bool get isGoogleOnly {
    final p = _auth.currentUser?.providerData.map((i) => i.providerId) ?? [];
    return p.contains('google.com') && !p.contains('password');
  }

  /// Signs in (or creates the account, the first time) with Google. Returns
  /// false if the person closed the account chooser. The vault is then either
  /// opened from this phone's saved key, or left for the PIN screens.
  Future<bool> signInWithGoogle() async {
    final completer = Completer<void>();
    completer.future.ignore();
    _unlockCompleter = completer;
    _pendingPassword = null;
    try {
      if (!_googleReady) {
        await GoogleSignIn.instance
            .initialize(serverClientId: _googleServerClientId);
        _googleReady = true;
      }
      final GoogleSignInAccount account;
      try {
        account = await GoogleSignIn.instance.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled ||
            e.code == GoogleSignInExceptionCode.interrupted) {
          if (!completer.isCompleted) completer.complete();
          return false;
        }
        rethrow;
      }
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw Exception('Google did not return a sign-in token.');
      }
      final cred = await _auth
          .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      final uid = cred.user!.uid;
      // Same phone as before → the saved key opens the vault with no PIN.
      await KeyVault.instance.loadCached(uid);
      if (!completer.isCompleted) completer.complete();
      return true;
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e, StackTrace.current);
      }
      rethrow;
    }
  }

  /// A Google account that has no vault yet (brand new) and so must make a PIN
  /// before anything is stored.
  Future<bool> needsVaultSetup(String uid) async {
    if (KeyVault.instance.isUnlocked || !isGoogleOnly) return false;
    try {
      final keys = await FirestoreService.instance
          .fetchKeys(uid)
          .timeout(const Duration(seconds: 8));
      return keys == null;
    } catch (_) {
      return false;
    }
  }

  /// 'pin' or 'passphrase' for a Google account's vault secret; null for older
  /// (password) vaults. Drives the wording and the keypad on the unlock screen.
  Future<String?> vaultSecretKind(String uid) async {
    try {
      final keys = await FirestoreService.instance
          .fetchKeys(uid)
          .timeout(const Duration(seconds: 8));
      return keys?['pwKind'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// First-time vault for a Google account: wraps a new data key with
  /// [secret] and a new recovery key, then writes the profile. Returns the
  /// recovery key to show once.
  Future<String> createVaultWithSecret(String secret,
      {required String kind}) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Sign in first.');
    final recoveryKey = await _bootstrapKeys(user.uid, secret, kind: kind);
    await _db.collection('users').doc(user.uid).set(await _profileDoc(
        UserProfile(
          uid: user.uid,
          email: user.email ?? '',
          displayName: user.displayName,
          createdAt: DateTime.now(),
        ),
        deleteLegacy: false));
    return recoveryKey;
  }

  /// Opens the vault with the recovery key alone (a forgotten PIN). The caller
  /// then asks for a new PIN and calls [replaceVaultSecret].
  Future<void> unlockWithRecoveryKey(String uid, String recoveryKey) async {
    final keys = await FirestoreService.instance.fetchKeys(uid);
    if (keys == null) throw Exception('No encryption keys for this account.');
    final cs = CryptoService.instance;
    final salt = base64Decode(keys['salt'] as String);
    final List<int> dek;
    try {
      dek = await cs.decryptBytes(
          keys['wrapRec'] as String, await cs.deriveRecoveryKek(recoveryKey, salt));
    } catch (_) {
      throw const VaultPasswordMismatch(recovery: true);
    }
    await KeyVault.instance.setDek(uid, dek);
  }

  /// With the vault open, lock it under a new PIN / passphrase.
  Future<void> replaceVaultSecret(String uid, String secret,
      {required String kind}) async {
    final dek = KeyVault.instance.dek;
    final keys = await FirestoreService.instance.fetchKeys(uid);
    if (dek == null || keys == null) throw Exception('Unlock your data first.');
    final cs = CryptoService.instance;
    final salt = base64Decode(keys['salt'] as String);
    await FirestoreService.instance.saveKeys(uid, {
      ...keys,
      'wrapPw': await cs.encryptBytes(dek, await cs.deriveKek(secret, salt)),
      'pwKind': kind,
    });
  }

  /// Google account, PIN and recovery key all lost: erase the encrypted data
  /// and start a new vault (the next screen asks for a new PIN).
  Future<void> startFreshGoogle() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Sign in first.');
    await _reauthGoogle(user);
    await FirestoreService.instance.deleteAllUserData(user.uid);
    await signOutLocalOnly(user.uid);
  }

  /// Fresh Google confirmation before something sensitive (delete, erase).
  Future<void> _reauthGoogle(User user) async {
    if (!_googleReady) {
      await GoogleSignIn.instance
          .initialize(serverClientId: _googleServerClientId);
      _googleReady = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw Exception('Google did not confirm it is you.');
    await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: idToken));
  }

  // ── End-to-end encryption key handling ─────────────────────

  /// Generate a fresh DEK, wrap it by both the password and a new recovery
  /// key, persist the wrapped copies, and unlock the in-memory vault.
  Future<String> _bootstrapKeys(String uid, String password,
      {String? kind}) async {
    final cs = CryptoService.instance;
    final salt = cs.randomBytes(16);
    final dek = cs.randomBytes(32);
    final recoveryKey = cs.generateRecoveryKey();
    final pwKek = await cs.deriveKek(password, salt);
    final recKek = await cs.deriveRecoveryKek(recoveryKey, salt);

    await FirestoreService.instance.saveKeys(uid, {
      'v': 1,
      'salt': base64Encode(salt),
      'wrapPw': await cs.encryptBytes(dek, pwKek),
      'wrapRec': await cs.encryptBytes(dek, recKek),
      if (kind != null) 'pwKind': kind,
    });
    await KeyVault.instance.setDek(uid, dek);
    return recoveryKey;
  }

  /// Unlock the vault using the login password (called right after sign-in).
  Future<void> unlockWithPassword(String uid, String password) async {
    final keys = await FirestoreService.instance.fetchKeys(uid);
    if (keys == null) return; // pre-encryption / phone-only account
    final cs = CryptoService.instance;
    final salt = base64Decode(keys['salt'] as String);
    final kek = await cs.deriveKek(password, salt);
    final List<int> dek;
    try {
      dek = await cs.decryptBytes(keys['wrapPw'] as String, kek);
    } catch (_) {
      throw const VaultPasswordMismatch();
    }
    await KeyVault.instance.setDek(uid, dek);
    _pendingPassword = null;
  }

  /// On app restart with a persisted session, restore the DEK from secure
  /// storage. Returns true if the vault is ready.
  Future<bool> ensureUnlocked(String uid) async {
    if (KeyVault.instance.isUnlocked) return true;
    // If signInWithEmail is still running its unlockWithPassword step, wait
    // for it to finish before deciding whether we need a manual unlock.
    final pending = _unlockCompleter;
    if (pending != null) {
      try {
        await pending.future;
      } catch (_) {}
      if (KeyVault.instance.isUnlocked) return true;
      // Unlock didn't happen (failed or legacy account) — fall through below.
    }
    if (await KeyVault.instance.loadCached(uid)) return true;
    // No keys doc at all → nothing to unlock (legacy account).
    // Bound the network read: when offline (or on a flaky connection) a
    // Firestore .get() can hang indefinitely, which would freeze the splash
    // forever. On timeout we fall through to the password unlock screen
    // instead of leaving the user staring at a stuck loader.
    try {
      final keys = await FirestoreService.instance
          .fetchKeys(uid)
          .timeout(const Duration(seconds: 8));
      return keys == null;
    } catch (_) {
      return false;
    }
  }

  /// Recover access with the one-time recovery key, then re-wrap the DEK
  /// under a new password so future logins work normally.
  Future<void> restoreWithRecovery({
    required String uid,
    required String recoveryKey,
    String? newPassword,
  }) async {
    final password = newPassword ?? _pendingPassword;
    if (password == null || password.isEmpty) {
      throw Exception('Enter a new password.');
    }
    final keys = await FirestoreService.instance.fetchKeys(uid);
    if (keys == null) throw Exception('No encryption keys for this account.');
    final cs = CryptoService.instance;
    final salt = base64Decode(keys['salt'] as String);
    final recKek = await cs.deriveRecoveryKek(recoveryKey, salt);
    final List<int> dek;
    try {
      dek = await cs.decryptBytes(keys['wrapRec'] as String, recKek);
    } catch (_) {
      throw const VaultPasswordMismatch(recovery: true);
    }
    final pwKek = await cs.deriveKek(password, salt);
    await FirestoreService.instance.saveKeys(uid, {
      ...keys,
      'wrapPw': await cs.encryptBytes(dek, pwKek),
    });
    await KeyVault.instance.setDek(uid, dek);
    _pendingPassword = null;
  }

  /// Last resort when BOTH the password and the recovery key are lost: erase
  /// the encrypted data, keep the login, and start with a brand-new vault.
  /// Returns the new recovery key. [password] is the current login password
  /// (re-confirmed with Firebase first).
  Future<String> startFresh(String password) async {
    final r = await _reauth(password);
    final user = r.user;
    final uid = user.uid;
    await FirestoreService.instance.deleteAllUserData(uid);
    await signOutLocalOnly(uid);
    final recoveryKey = await _bootstrapKeys(uid, password);
    await _db.collection('users').doc(uid).set(await _profileDoc(
        UserProfile(
          uid: uid,
          email: user.email ?? '',
          displayName: user.displayName,
          createdAt: DateTime.now(),
        ),
        deleteLegacy: false));
    _pendingPassword = null;
    return recoveryKey;
  }

  /// Re-confirm the signed-in user's password with Firebase (required before
  /// sensitive changes) and return their keys doc + salt.
  Future<({User user, Map<String, dynamic>? keys})> _reauth(String password,
      {bool confirmGoogle = false}) async {
    final user = _auth.currentUser;
    if (user != null && isGoogleOnly) {
      // No login password: the vault PIN is the proof, and for the heaviest
      // actions Google confirms it is really the account owner.
      final keys = await FirestoreService.instance.fetchKeys(user.uid);
      if (keys != null) {
        final cs = CryptoService.instance;
        try {
          await cs.decryptBytes(keys['wrapPw'] as String,
              await cs.deriveKek(password, base64Decode(keys['salt'] as String)));
        } catch (_) {
          throw Exception('That PIN is not right.');
        }
      }
      if (confirmGoogle) {
        try {
          await _reauthGoogle(user);
        } on GoogleSignInException {
          throw Exception('Google sign-in was cancelled.');
        }
      }
      return (user: user, keys: keys);
    }
    final email = user?.email;
    if (user == null || email == null) {
      throw Exception('Sign in with email to do this.');
    }
    try {
      await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password));
    } on FirebaseAuthException catch (e) {
      throw Exception(e.code == 'wrong-password' || e.code == 'invalid-credential'
          ? 'That password is not right.'
          : (e.message ?? 'Could not confirm your password.'));
    }
    return (user: user, keys: await FirestoreService.instance.fetchKeys(user.uid));
  }

  /// Change the login password AND re-wrap the vault key under it, so the
  /// encrypted data keeps opening with the new password.
  Future<void> changePassword(
      {required String current,
      required String next,
      String? kind}) async {
    final r = await _reauth(current);
    final keys = r.keys;
    final google = isGoogleOnly; // PIN change: no login password to update
    Map<String, dynamic>? rewrapped;
    if (keys != null) {
      final cs = CryptoService.instance;
      final salt = base64Decode(keys['salt'] as String);
      final dek = await cs.decryptBytes(
          keys['wrapPw'] as String, await cs.deriveKek(current, salt));
      rewrapped = {
        ...keys,
        'wrapPw': await cs.encryptBytes(dek, await cs.deriveKek(next, salt)),
        if (kind != null) 'pwKind': kind,
      };
    }
    if (!google) await r.user.updatePassword(next);
    if (rewrapped != null) {
      try {
        await FirestoreService.instance.saveKeys(r.user.uid, rewrapped);
      } catch (e) {
        // Keep login password and vault lock in step: put the old one back.
        if (!google) {
          try {
            await r.user.updatePassword(current);
          } catch (_) {}
        }
        rethrow;
      }
    }
  }

  /// Make a NEW recovery key (the old one stops working) and return it so the
  /// UI can show it once. Needs the password, to prove it's the owner.
  Future<String> regenerateRecoveryKey(String password) async {
    final r = await _reauth(password);
    final keys = r.keys;
    if (keys == null) throw Exception('This account has no encryption keys.');
    final cs = CryptoService.instance;
    final salt = base64Decode(keys['salt'] as String);
    final dek = await cs.decryptBytes(
        keys['wrapPw'] as String, await cs.deriveKek(password, salt));
    final recoveryKey = cs.generateRecoveryKey();
    await FirestoreService.instance.saveKeys(r.user.uid, {
      ...keys,
      'wrapRec': await cs.encryptBytes(
          dek, await cs.deriveRecoveryKek(recoveryKey, salt)),
    });
    return recoveryKey;
  }

  /// Permanently delete the account: every transaction, budget, goal, key and
  /// setting stored for it, then the login itself, then this device's copy.
  Future<void> deleteAccount(String password) async {
    final r = await _reauth(password, confirmGoogle: true);
    final uid = r.user.uid;
    // Confirm pending writes before starting destructive work. If sync is
    // unavailable, let the caller report the failure and retry later.
    await FirebaseFirestore.instance
        .waitForPendingWrites()
        .timeout(const Duration(seconds: 8));
    await SyncOutbox.instance.clearFor(uid);
    await FirestoreService.instance.deleteAllUserData(uid);
    await r.user.delete();
    await signOutLocalOnly(uid);
  }

  /// The local half of [signOut]: forget this account's keys and per-account
  /// prefs on this device.
  Future<void> signOutLocalOnly(String uid) async {
    _unlockCompleter = null;
    _pendingPassword = null;
    await KeyVault.instance.clear(uid);
    try {
      final p = await SharedPreferences.getInstance();
      for (final k in _perAccountPrefs) {
        await p.remove(k);
      }
      for (final k in p.getKeys().where((k) => k.startsWith('gam_'))) {
        await p.remove(k);
      }
      await p.remove(_cacheKey(uid));
      await CategoryRules.instance.clear();
      await SmsTemplates.instance.clear();
      await CardDues.instance.clear();
      SmsImportService.instance.reset();
    } catch (_) {}
  }

  /// For accounts created before E2E existed: generate keys (if missing) and
  /// re-encrypt all existing plaintext data. Returns a fresh recovery key when
  /// keys had to be created (so the UI can show it once), else null.
  Future<String?> setupEncryptionNow(String uid, String password) async {
    String? recoveryKey;
    final keys = await FirestoreService.instance.fetchKeys(uid);
    if (keys == null) {
      recoveryKey = await _bootstrapKeys(uid, password); // creates + unlocks
    } else if (!KeyVault.instance.isUnlocked) {
      await unlockWithPassword(uid, password);
    }
    await FirestoreService.instance.migrateToEncrypted(uid);
    final p = await loadProfile(uid);
    if (p != null) await saveProfile(p); // encrypts income
    return recoveryKey;
  }

  // ── Phone auth (unchanged) ─────────────────────────────────

  Future<String> startPhoneVerification(String e164Phone) async {
    final completer = Completer<String>();
    await _auth.verifyPhoneNumber(
      phoneNumber: e164Phone,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (_) {},
      verificationFailed: (e) => completer.completeError(e),
      codeSent: (verificationId, _) {
        if (!completer.isCompleted) completer.complete(verificationId);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }

  Future<UserCredential> confirmOtp({
    required String verificationId,
    required String smsCode,
  }) {
    final cred = PhoneAuthProvider.credential(
        verificationId: verificationId, smsCode: smsCode);
    return _auth.signInWithCredential(cred);
  }

  /// SharedPreferences keys holding one account's data (see [signOut]).
  static const _perAccountPrefs = [
    'current_uid',
    'blocked_senders',
    'village_v1',
    'sms_hwm_ms',
    'last_sms_sync',
    'sms_recent_hashes',
    'sms_reparse_version',
    'streak_current',
    'streak_best',
    'streak_last',
    'last_txn_account',
    'last_budget_alert',
    'dash_hidden',
  ];

  /// Is this saved login still a real account? If it was deleted or disabled
  /// on the server (e.g. from the Firebase console), Firebase keeps the old
  /// session until its token next refreshes, so we check explicitly and sign
  /// out right away. Offline / transient failures keep the session.
  Future<void> validateSession() async {
    final u = _auth.currentUser;
    if (u == null) return;
    try {
      await u.getIdToken(true);
      await u.reload();
    } on FirebaseAuthException catch (e) {
      const gone = {
        'user-not-found',
        'user-disabled',
        'user-token-expired',
        'invalid-user-token',
      };
      if (gone.contains(e.code)) await signOut();
    } catch (_) {/* offline: keep the session */}
  }

  Future<void> signOut() async {
    // Clear the keys the background SMS isolate uses, so it can't write to the
    // signed-out account on the next incoming SMS — and everything else that
    // belongs to this account rather than the device, so the next person to
    // sign in on this phone starts clean. Device settings (theme, currency,
    // app lock, privacy eye) stay.
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await signOutLocalOnly(uid);
    } else {
      _unlockCompleter = null;
    }
    // Forget the Google choice too, so the next sign-in shows the account
    // chooser instead of silently re-using this one.
    try {
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  // ── Local profile cache ─────────────────────────────────────────────
  // Name, photo and income are kept on this phone (encrypted with the vault
  // key) so the app shows them the instant it opens instead of waiting for a
  // network read and a decrypt. The cloud copy is still the source of truth:
  // every load refreshes this one.
  static String _cacheKey(String uid) => 'profile_cache_$uid';

  Future<void> _writeProfileCache(UserProfile p) async {
    final dek = KeyVault.instance.dek;
    if (dek == null) return;
    try {
      final blob = await CryptoService.instance.encryptJson({
        'email': p.email,
        'name': p.displayName,
        'phone': p.phone,
        'currency': p.currency,
        'income': p.monthlyIncome,
        'created': p.createdAt.millisecondsSinceEpoch,
        if (p.photoBytes != null) 'photo': base64Encode(p.photoBytes!),
      }, dek);
      await (await SharedPreferences.getInstance())
          .setString(_cacheKey(p.uid), blob);
    } catch (_) {/* cache is best-effort */}
  }

  /// The last known profile, straight from this phone; null if there is none
  /// or the vault isn't open yet.
  Future<UserProfile?> cachedProfile(String uid) async {
    try {
      if (!KeyVault.instance.isUnlocked) await ensureUnlocked(uid);
      final dek = KeyVault.instance.dek;
      if (dek == null) return null;
      final blob = (await SharedPreferences.getInstance())
          .getString(_cacheKey(uid));
      if (blob == null) return null;
      final m = await CryptoService.instance.decryptJson(blob, dek);
      return UserProfile(
        uid: uid,
        email: (m['email'] as String?) ?? '',
        displayName: m['name'] as String?,
        phone: m['phone'] as String?,
        currency: (m['currency'] as String?) ?? 'INR',
        monthlyIncome: (m['income'] as num?)?.toDouble() ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            (m['created'] as num?)?.toInt() ?? 0),
        photoBytes: m['photo'] is String
            ? Uint8List.fromList(base64Decode(m['photo'] as String))
            : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<UserProfile?> loadProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    final data = Map<String, dynamic>.from(doc.data()!);
    // Right after sign-in Firebase reports the user before the vault has
    // finished unlocking; decrypting now would drop the salary and photo.
    try {
      await ensureUnlocked(uid);
    } catch (_) {/* still locked: the unlock screen reloads the profile */}
    final dek = KeyVault.instance.dek;
    if (data['incomeEnc'] is String && dek != null) {
      try {
        final dec = await CryptoService.instance
            .decryptJson(data['incomeEnc'] as String, dek);
        data['monthlyIncome'] = (dec['income'] as num?)?.toDouble() ?? 0;
      } catch (_) {/* leave as-is if it can't be decrypted */}
    }
    var profile = UserProfile.fromMap(uid, data);
    if (data['photoEnc'] is String && dek != null) {
      try {
        final bytes = await CryptoService.instance
            .decryptBytes(data['photoEnc'] as String, dek);
        profile = profile.copyWith(photoBytes: Uint8List.fromList(bytes));
      } catch (_) {/* picture stays empty if it can't be decrypted */}
    }
    if (dek != null) unawaited(_writeProfileCache(profile));
    return profile;
  }

  Future<void> saveProfile(UserProfile p) async {
    // Keep the on-phone copy current straight away (the cloud write may wait
    // on the network).
    unawaited(_writeProfileCache(p));
    await _db
        .collection('users')
        .doc(p.uid)
        .set(await _profileDoc(p, deleteLegacy: true), SetOptions(merge: true));
  }
}

/// Thrown when a password (or recovery key) can't open the encrypted vault.
class VaultPasswordMismatch implements Exception {
  final bool recovery;
  const VaultPasswordMismatch({this.recovery = false});
  @override
  String toString() => recovery
      ? "That recovery key doesn't match this account."
      : "That password doesn't open your encrypted data.";
}
