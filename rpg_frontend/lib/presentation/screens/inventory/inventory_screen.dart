import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/inventory_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:lucide_icons/lucide_icons.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        child: shopAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: _RetryMessage(
              message: friendlyError(err),
              onRetry: () => ref.invalidate(shopProvider),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const Center(child: Text('The shop is empty today.'));
            }
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.7,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final canAfford = currentGold >= item.cost;
                final highEnoughLevel = currentLevel >= item.requiredLevel;
                final canBuy = canAfford && highEnoughLevel && !item.isOwned;

                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color:
                            item.isOwned ? AppTheme.accent : Colors.transparent,
                        width: 2),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Container(
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0D100C),
                            borderRadius:
                                BorderRadius.vertical(top: Radius.circular(9)),
                          ),
                          child: item.iconUrl.isEmpty
                              ? Icon(_getIconForType(item.type), size: 48)
                              : Image.network(
                                  item.iconUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Icon(
                                      _getIconForType(item.type),
                                      size: 48),
                                ),
                        ),
                      ),
                      // Details
                      Expanded(
                        flex: 4,
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 4),
                              Text(
                                  'Lvl ${item.requiredLevel} • ${item.type.toUpperCase()}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.textSecondary)),
                              const SizedBox(height: 8),

                              // Stats preview
                              if (item.statBoosts.isNotEmpty)
                                Row(
                                  children: [
                                    const Icon(LucideIcons.arrowUpCircle,
                                        size: 12, color: AppTheme.accent),
                                    const SizedBox(width: 4),
                                    Text(
                                      item.statBoosts.entries
                                          .map((e) => '+${e.value} ${e.key}')
                                          .join(', '),
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: AppTheme.accent,
                                          fontWeight: FontWeight.bold),
                                    )
                                  ],
                                ),

                              const Spacer(),

                              // Buy Button
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: item.isEquipped
                                        ? AppTheme.accent.withValues(alpha: 0.25)
                                        : item.isOwned
                                            ? AppTheme.surface
                                            : (canBuy
                                                ? AppTheme.primary
                                                : Colors.grey.shade800),
                                    foregroundColor: item.isEquipped
                                        ? AppTheme.accent
                                        : Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 0),
                                    minimumSize: const Size(0, 36),
                                  ),
                                  onPressed: item.isEquipped
                                      ? null
                                      : item.isOwned
                                          ? () async {
                                              final success = await ref
                                                  .read(shopProvider.notifier)
                                                  .equipItem(item);
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(SnackBar(
                                                  content: Text(success
                                                      ? '${item.name} equipped'
                                                      : 'Failed to equip item.'),
                                                  backgroundColor: success
                                                      ? AppTheme.accent
                                                      : AppTheme.danger,
                                                ));
                                              }
                                            }
                                      : () async {
                                          if (!highEnoughLevel) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(SnackBar(
                                                    content: Text(
                                                        'Level ${item.requiredLevel} required!'),
                                                    backgroundColor:
                                                        AppTheme.danger));
                                            return;
                                          }
                                          if (!canAfford) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(const SnackBar(
                                                    content: Text(
                                                        'Not enough Gold!'),
                                                    backgroundColor:
                                                        AppTheme.danger));
                                            return;
                                          }

                                          final success = await ref
                                              .read(shopProvider.notifier)
                                              .buyItem(item.id);
                                          if (success && context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(const SnackBar(
                                                    content:
                                                        Text('Item Purchased!'),
                                                    backgroundColor:
                                                        AppTheme.accent));
                                          }
                                        },
                                  child: item.isEquipped
                                      ? const Text('Equipped',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold))
                                      : item.isOwned
                                          ? const Text('Equip',
                                              style: TextStyle(fontSize: 12))
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(Icons.monetization_on,
                                                size: 14,
                                                color: AppTheme.secondary),
                                            const SizedBox(width: 4),
                                            Text(item.cost.toString(),
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12)),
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
            );
          },
        ),
      ),
    );
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'head':
        return LucideIcons.hardHat;
      case 'chest':
        return LucideIcons.shirt;
      case 'legs':
        return LucideIcons.triangle;
      case 'weapon':
        return LucideIcons.sword;
      default:
        return LucideIcons.box;
    }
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
