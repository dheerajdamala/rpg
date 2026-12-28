import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/inventory_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  static const _filters = ['all', 'owned', 'weapon', 'chest', 'head', 'feet'];
  String _selectedFilter = 'all';

  Color _rarityColor(String rarity) {
    switch (rarity.toLowerCase()) {
      case 'uncommon':
        return AppTheme.accent;
      case 'rare':
        return Colors.lightBlueAccent;
      case 'epic':
        return const Color(0xFFB066FF);
      case 'legendary':
        return const Color(0xFFFF9F1C);
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'head':
        return LucideIcons.hardHat;
      case 'chest':
        return LucideIcons.shirt;
      case 'legs':
      case 'feet':
        return LucideIcons.triangle;
      case 'weapon':
        return LucideIcons.sword;
      default:
        return LucideIcons.box;
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(shopProvider);
    final userAsync = ref.watch(userProvider);

    final currentGold = userAsync.value?.gold ?? 0;
    final currentLevel = userAsync.value?.level ?? 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Blacksmith & Shop'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.monetization_on,
                    color: AppTheme.secondary, size: 20),
                const SizedBox(width: 4),
                Text(
                  currentGold.toString(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: AppTheme.secondary),
                ),
              ],
            ),
          )
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF070806), Color(0xFF171A12)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: _filters.map((f) {
                  final active = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        f[0].toUpperCase() + f.substring(1),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: active ? Colors.black : AppTheme.textPrimary,
                        ),
                      ),
                      selected: active,
                      selectedColor: AppTheme.secondary,
                      backgroundColor: AppTheme.surfaceVariant,
                      onSelected: (_) => setState(() => _selectedFilter = f),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: shopAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(
                  child: _RetryMessage(
                    message: friendlyError(err),
                    onRetry: () => ref.invalidate(shopProvider),
                  ),
                ),
                data: (items) {
                  final filtered = items.where((item) {
                    if (_selectedFilter == 'all') return true;
                    if (_selectedFilter == 'owned') return item.isOwned;
                    return item.type == _selectedFilter;
                  }).toList();

                  if (filtered.isEmpty) {
                    return RefreshIndicator(
                      color: AppTheme.secondary,
                      onRefresh: () =>
                          ref.read(shopProvider.notifier).refresh(),
                      child: ListView(
                        children: const [
                          SizedBox(height: 160),
                          Center(
                              child: Text('No items match this filter.',
                                  style: TextStyle(
                                      color: AppTheme.textSecondary))),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    color: AppTheme.secondary,
                    onRefresh: () => ref.read(shopProvider.notifier).refresh(),
                    child: GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.68,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final canAfford = currentGold >= item.cost;
                        final highEnoughLevel =
                            currentLevel >= item.requiredLevel;
                        final canBuy =
                            canAfford && highEnoughLevel && !item.isOwned;
                        final rarityCol = _rarityColor(item.rarity);

                        return Container(
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: item.isEquipped
                                  ? AppTheme.accent
                                  : item.isOwned
                                      ? AppTheme.primary
                                      : rarityCol.withValues(alpha: 0.45),
                              width: item.isEquipped ? 2.2 : 1.2,
                            ),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Stack(
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF0D100C),
                                        borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(11)),
                                      ),
                                      child: item.iconUrl.isEmpty
                                          ? Icon(_getIconForType(item.type),
                                              size: 48, color: rarityCol)
                                          : ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                      top: Radius.circular(11)),
                                              child: Image.network(
                                                item.iconUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    Icon(
                                                        _getIconForType(
                                                            item.type),
                                                        size: 48,
                                                        color: rarityCol),
                                              ),
                                            ),
                                    ),
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.72),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                              color: rarityCol
                                                  .withValues(alpha: 0.7)),
                                        ),
                                        child: Text(
                                          item.rarity.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.bold,
                                            color: rarityCol,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Padding(
                                  padding: const EdgeInsets.all(10.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 3),
                                      Text(
                                          'Lvl ${item.requiredLevel} • ${item.type.toUpperCase()}',
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: AppTheme.textSecondary)),
                                      const SizedBox(height: 6),
                                      if (item.statBoosts.isNotEmpty)
                                        Row(
                                          children: [
                                            const Icon(
                                                LucideIcons.arrowUpCircle,
                                                size: 12,
                                                color: AppTheme.accent),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                item.statBoosts.entries
                                                    .map((e) =>
                                                        '+${e.value} ${e.key}')
                                                    .join(', '),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 10,
                                                    color: AppTheme.accent,
                                                    fontWeight:
                                                        FontWeight.bold),
                                              ),
                                            )
                                          ],
                                        ),
                                      const Spacer(),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: item.isEquipped
                                                ? AppTheme.accent
                                                    .withValues(alpha: 0.25)
                                                : item.isOwned
                                                    ? AppTheme.surface
                                                    : (canBuy
                                                        ? AppTheme.primary
                                                        : Colors.grey.shade800),
                                            foregroundColor: item.isEquipped
                                                ? AppTheme.accent
                                                : Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 0),
                                            minimumSize: const Size(0, 34),
                                          ),
                                          onPressed: item.isEquipped
                                              ? null
                                              : item.isOwned
                                                  ? () async {
                                                      final success = await ref
                                                          .read(shopProvider
                                                              .notifier)
                                                          .equipItem(item);
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                                SnackBar(
                                                          content: Text(success
                                                              ? '${item.name} equipped'
                                                              : 'Failed to equip item.'),
                                                          backgroundColor:
                                                              success
                                                                  ? AppTheme
                                                                      .accent
                                                                  : AppTheme
                                                                      .danger,
                                                        ));
                                                      }
                                                    }
                                                  : () async {
                                                      if (!highEnoughLevel) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(SnackBar(
                                                                content: Text(
                                                                    'Level ${item.requiredLevel} required!'),
                                                                backgroundColor:
                                                                    AppTheme
                                                                        .danger));
                                                        return;
                                                      }
                                                      if (!canAfford) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(const SnackBar(
                                                                content: Text(
                                                                    'Not enough Gold!'),
                                                                backgroundColor:
                                                                    AppTheme
                                                                        .danger));
                                                        return;
                                                      }
                                                      final success = await ref
                                                          .read(shopProvider
                                                              .notifier)
                                                          .buyItem(item.id);
                                                      if (context.mounted) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(SnackBar(
                                                                content: Text(success
                                                                    ? 'Purchased ${item.name}!'
                                                                    : 'Purchase failed.'),
                                                                backgroundColor: success
                                                                    ? AppTheme
                                                                        .accent
                                                                    : AppTheme
                                                                        .danger));
                                                      }
                                                    },
                                          child: item.isEquipped
                                              ? const Text('Equipped',
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold))
                                              : item.isOwned
                                                  ? const Text('Equip',
                                                      style: TextStyle(
                                                          fontSize: 12))
                                                  : !highEnoughLevel
                                                      ? Text(
                                                          'Lvl ${item.requiredLevel}',
                                                          style: const TextStyle(
                                                              fontSize: 11,
                                                              color: AppTheme
                                                                  .textSecondary))
                                                      : Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          children: [
                                                            const Icon(
                                                                Icons
                                                                    .monetization_on,
                                                                size: 14,
                                                                color: AppTheme
                                                                    .secondary),
                                                            const SizedBox(
                                                                width: 4),
                                                            Text(
                                                                item.cost
                                                                    .toString(),
                                                                style: const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    fontSize:
                                                                        12)),
                                                          ],
                                                        ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RetryMessage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _RetryMessage({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(LucideIcons.refreshCw),
          label: const Text('Retry'),
        ),
      ],
    );
  }
}
