import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((_) => AuthService.instance);

/// Starts from the user Firebase already restored from this phone, so the
/// app knows at once whether you're signed in: no waiting screen.
final authStateProvider = StreamProvider<User?>((ref) async* {
  final auth = ref.read(authServiceProvider);
  yield auth.currentUser;
  yield* auth.authStateChanges;
});

final currentUserIdProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider).asData?.value?.uid;
});

bool _sameProfile(UserProfile a, UserProfile b) =>
    a.displayName == b.displayName &&
    a.phone == b.phone &&
    a.monthlyIncome == b.monthlyIncome &&
    a.currency == b.currency &&
    (a.photoBytes?.length ?? 0) == (b.photoBytes?.length ?? 0);

/// Shows the profile saved on this phone immediately (name, photo, income),
/// then quietly refreshes it from the cloud; screens update only if something
/// actually changed.
final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return null;
  final auth = ref.read(authServiceProvider);
  final cached = await auth.cachedProfile(uid);
  if (cached != null) {
    unawaited(auth.loadProfile(uid).then((fresh) {
      if (fresh != null && !_sameProfile(fresh, cached)) {
        ref.invalidateSelf();
      }
    }).catchError((_) {/* offline: the saved copy stays */}));
    return cached;
  }
  return auth.loadProfile(uid);
});
