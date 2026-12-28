import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/inventory_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/presentation/widgets/item_artwork.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  static const _filters = [
    'all',
    'owned',
    'weapon',
    'head',
    'chest',
    'legs',
    'feet',
  ];
  String _selectedFilter = 'all';

  Color _rarityColor(String rarity) {
    switch (rarity.toLowerCase()) {
      case 'uncommon':
        return AppTheme.accent;
      case 'rare':
        return const Color(0xFF60A5FA);
      case 'epic':
        return const Color(0xFFA78BFA);
      case 'legendary':
        return AppTheme.primary;
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _safeSlotIcon(String type) {
    switch (type) {
      case 'head':
        return LucideIcons.hardHat;
      case 'chest':
        return LucideIcons.shirt;
      case 'legs':
        return LucideIcons.shield;
      case 'feet':
        return Icons.directions_walk;
      case 'weapon':
        return LucideIcons.sword;
      default:
        return LucideIcons.box;
    }
  }

  String _label(String f) => f == 'legs'
      ? 'Shield'
      : (f[0].toUpperCase() + f.substring(1));

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(shopProvider);
    final user = ref.watch(userProvider).value;
    final gold = user?.gold ?? 0;
    final level = user?.level ?? 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Armory'),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.coins,
                    color: AppTheme.primary, size: 15),
                const SizedBox(width: 5),
                Text(
                  '$gold',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final f = _filters[i];
                final active = _selectedFilter == f;
                return ChoiceChip(
                  label: Text(_label(f), style: const TextStyle(fontSize: 12)),
                  selected: active,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedFilter = f),
                );
              },
            ),
          ),
          Expanded(
            child: shopAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(friendlyError(err)),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(shopProvider),
                      child: const Text('Retry'),
                    ),
                  ],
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
                    color: AppTheme.primary,
                    onRefresh: () =>
                        ref.read(shopProvider.notifier).refresh(),
                    child: ListView(
                      children: const [
                        SizedBox(height: 140),
                        Center(
                          child: Text(
                            'No gear in this category yet.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  color: AppTheme.primary,
                  onRefresh: () => ref.read(shopProvider.notifier).refresh(),
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.63,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, index) {
                      final item = filtered[index];
                      final canAfford = gold >= item.cost;
                      final unlocked = level >= item.requiredLevel;
                      final rColor = _rarityColor(item.rarity);

                      return Container(
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: item.isEquipped
                                ? AppTheme.primary
                                : AppTheme.border,
                            width: item.isEquipped ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Stack(
                                children: [
                                  SizedBox.expand(
                                    child: ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                          top: Radius.circular(11)),
                                      child: ItemArtwork(
                                        itemId: item.id,
                                        fallbackUrl: item.iconUrl,
                                        fallbackIcon:
                                            _safeSlotIcon(item.type),
                                        accentColor: rColor,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 7,
                                    left: 7,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC0A0A0D),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                            color: rColor.withValues(
                                                alpha: 0.55)),
                                      ),
                                      child: Text(
                                        item.rarity.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                          color: rColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_label(item.type)} · Lvl ${item.requiredLevel}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      item.statBoosts.entries
                                          .map((e) => '+${e.value} ${e.key}')
                                          .join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.accent,
                                      ),
                                    ),
                                    const Spacer(),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 34,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: item.isEquipped
                                              ? AppTheme.primary
                                                  .withValues(alpha: 0.16)
                                              : item.isOwned
                                                  ? AppTheme.surfaceVariant
                                                  : (unlocked && canAfford)
                                                      ? AppTheme.primary
                                                      : AppTheme.surfaceVariant,
                                          foregroundColor: item.isEquipped
                                              ? AppTheme.primary
                                              : item.isOwned
                                                  ? AppTheme.textPrimary
                                                  : (unlocked && canAfford)
                                                      ? const Color(0xFF141108)
                                                      : AppTheme.textMuted,
                                          padding: EdgeInsets.zero,
                                        ),
                                        onPressed: item.isEquipped
                                            ? null
                                            : item.isOwned
                                                ? () async {
                                                    final ok = await ref
                                                        .read(shopProvider
                                                            .notifier)
                                                        .equipItem(item);
                                                    if (!context.mounted) return;
                                                    ScaffoldMessenger.of(
                                                            context)
                                                        .showSnackBar(SnackBar(
                                                      content: Text(ok
                                                          ? '${item.name} equipped on your 3D hero.'
                                                          : 'Failed to equip item.'),
                                                    ));
                                                  }
                                                : () async {
                                                    if (!unlocked) {
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(SnackBar(
                                                              content: Text(
                                                                  'Requires Level ${item.requiredLevel}.')));
                                                      return;
                                                    }
                                                    if (!canAfford) {
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(const SnackBar(
                                                              content: Text(
                                                                  'Not enough gold.')));
                                                      return;
                                                    }
                                                    final ok = await ref
                                                        .read(shopProvider
                                                            .notifier)
                                                        .buyItem(item.id);
                                                    if (!context.mounted) return;
                                                    ScaffoldMessenger.of(
                                                            context)
                                                        .showSnackBar(SnackBar(
                                                      content: Text(ok
                                                          ? 'Purchased ${item.name}.'
                                                          : 'Purchase failed.'),
                                                    ));
                                                  },
                                        child: Text(
                                          item.isEquipped
                                              ? 'Equipped'
                                              : item.isOwned
                                                  ? 'Equip'
                                                  : !unlocked
                                                      ? 'Lvl ${item.requiredLevel}'
                                                      : '${item.cost} g',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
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
    );
  }
}
