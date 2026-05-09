import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/data/models/user.dart';
import 'package:rpg_frontend/services/api_client.dart';
import 'package:rpg_frontend/services/cache_store.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';

class UserRepository {
  final Ref ref;
  UserRepository(this.ref);

  Future<User?> fetchProfile() async {
    try {
      final dio = ref.read(apiClientProvider);
      final response = await dio.get('/users/me');

      if (response.data != null) {
        final data = Map<String, dynamic>.from(response.data);
        await CacheStore.writeJson('user_profile', data);
        return User.fromJson(data);
      }
      return null;
    } catch (e) {
      debugPrint('Failed to fetch user profile: $e');
      final cached =
          await CacheStore.readJson<Map<String, dynamic>>('user_profile');
      if (cached != null) return User.fromJson(cached);
      rethrow;
    }
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref);
});

// Provides the current user state to the UI.
// Listens to auth state: if logged out, returns null. If logged in, fetches profile.
final userProvider = FutureProvider<User?>((ref) async {
  final authState = ref.watch(authStateChangesProvider);

  if (authState.value == null) {
    return null;
  }

  return ref.read(userRepositoryProvider).fetchProfile();
});
