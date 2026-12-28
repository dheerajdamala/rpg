import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/data/models/user.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';
import 'package:rpg_frontend/services/api_client.dart';
import 'package:rpg_frontend/services/cache_store.dart';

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

  Future<void> updateProfile({
    String? name,
    String? rpgClass,
    String? avatarUrl,
  }) async {
    final dio = ref.read(apiClientProvider);
    final payload = <String, dynamic>{
      if (name != null) 'name': name,
      if (rpgClass != null) 'class': rpgClass,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
    };
    await dio.patch('/users/me', data: payload);
    ref.invalidate(userProvider);
  }
}

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref);
});

final userProvider = FutureProvider<User?>((ref) async {
  final authState = ref.watch(authStateChangesProvider);
  if (authState.value == null) return null;
  return ref.read(userRepositoryProvider).fetchProfile();
});
