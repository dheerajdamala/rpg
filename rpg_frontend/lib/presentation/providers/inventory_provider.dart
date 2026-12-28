import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/data/models/shop_item.dart';
import 'package:rpg_frontend/services/api_client.dart';
import 'package:rpg_frontend/services/cache_store.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';

class InventoryRepository {
  final Ref ref;
  InventoryRepository(this.ref);

  Future<List<ShopItem>> fetchShop() async {
    try {
      final dio = ref.read(apiClientProvider);
      final response = await dio.get('/inventory/shop');
      if (response.data != null) {
        final List data = response.data['items'] ?? [];
        await CacheStore.writeJson('shop_items', data);
        return data.map((json) => ShopItem.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      debugPrint('Failed to fetch shop: $e');
      final cached = await CacheStore.readJson<List<dynamic>>('shop_items');
      if (cached != null) {
        return cached
            .map((json) => ShopItem.fromJson(Map<String, dynamic>.from(json)))
            .toList();
      }
      rethrow;
    }
  }

  Future<bool> buyItem(String itemId) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.post('/inventory/purchase', data: {'itemId': itemId});

      // Successfully bought item, invalidate user profile to update Gold
      ref.invalidate(userProvider);
      return true;
    } catch (e) {
      debugPrint('Failed to buy item: $e');
      return false;
    }
  }

  Future<void> equipItem(ShopItem item) async {
    final dio = ref.read(apiClientProvider);
    await dio.patch('/character/equip', data: {
      'slot': item.type,
      'itemId': item.id,
    });
    ref.invalidate(userProvider);
  }
}

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(ref);
});

class ShopNotifier extends StateNotifier<AsyncValue<List<ShopItem>>> {
  final InventoryRepository _repository;

  ShopNotifier(this._repository) : super(const AsyncLoading()) {
    _loadShop();
  }

  Future<void> _loadShop() async {
    try {
      final items = await _repository.fetchShop();
      state = AsyncData(items);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<bool> buyItem(String itemId) async {
    final success = await _repository.buyItem(itemId);
    if (success && state.value != null) {
      // Optimistically update the UI to show it's owned
      state = AsyncData(
        state.value!
            .map((item) =>
                item.id == itemId ? item.copyWith(isOwned: true) : item)
            .toList(),
      );
    }
    return success;
  }

  Future<void> refresh() => _loadShop();

  Future<bool> equipItem(ShopItem item) async {
    try {
      await _repository.equipItem(item);
      if (state.value != null) {
        state = AsyncData(
          state.value!
              .map((entry) => entry.type == item.type
                  ? entry.copyWith(isEquipped: entry.id == item.id)
                  : entry)
              .toList(),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Failed to equip item: $e');
      return false;
    }
  }
}

final shopProvider =
    StateNotifierProvider<ShopNotifier, AsyncValue<List<ShopItem>>>((ref) {
  return ShopNotifier(ref.watch(inventoryRepositoryProvider));
});
