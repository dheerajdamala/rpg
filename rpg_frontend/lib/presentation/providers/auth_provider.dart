import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/services/api_client.dart';

// Provides the FirebaseAuth instance
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

// Stream provider that listens to auth state changes (login/logout)
final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

// Controller for login actions
class AuthController extends StateNotifier<AsyncValue<void>> {
  final FirebaseAuth _auth;
  final Ref _ref;

  AuthController(this._auth, this._ref) : super(const AsyncData(null));

  Future<void> signInWithEmailPassword(String email, String password) async {
    state = const AsyncLoading();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
          email: email, password: password);
      await _ensureGameProfile(credential.user, email);
      state = const AsyncData(null);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> registerWithEmailPassword(
    String email,
    String password,
    String name,
  ) async {
    state = const AsyncLoading();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _ensureGameProfile(credential.user, email, name: name);
      state = const AsyncData(null);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> _ensureGameProfile(
    User? user,
    String email, {
    String? name,
  }) async {
    if (user == null) {
      throw StateError('Firebase did not return a user.');
    }

    final dio = _ref.read(apiClientProvider);
    try {
      await dio.get('/users/me');
    } catch (_) {
      await _ref.read(apiClientProvider).post('/auth/register', data: {
        'uid': user.uid,
        'email': email,
        'name': (name?.trim().isNotEmpty ?? false)
            ? name!.trim()
            : email.split('@').first,
      });
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
  return AuthController(ref.watch(firebaseAuthProvider), ref);
});
