import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/widgets/xp_bar.dart';
import 'package:rpg_frontend/presentation/widgets/hp_bar.dart';
import 'package:rpg_frontend/presentation/widgets/stat_orb.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/services/app_updater.dart';
import 'package:lucide_icons/lucide_icons.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userProvider);

    return userAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) => Scaffold(
        body: Center(
          child: _RetryMessage(
            message: friendlyError(err),
            onRetry: () => ref.invalidate(userProvider),
          ),
        ),
      ),
      data: (user) {
        if (user == null) {
          return const Scaffold(
              body: Center(child: Text('No user data found.')));
        }

        return Scaffold(
          appBar: AppBar(
            title:
                Text(user.name, style: Theme.of(context).textTheme.titleLarge),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                      user.gold.toString(),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.secondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.system_update, color: AppTheme.accent),
                tooltip: 'Check for Updates',
                onPressed: () => AppUpdater.checkAndPrompt(context),
              ),
              IconButton(
                icon: const Icon(LucideIcons.logOut, color: AppTheme.danger),
                tooltip: 'Sign Out',
                onPressed: () {
                  ref.read(authControllerProvider.notifier).signOut();
                },
              ),
            ],
          ),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF070806), Color(0xFF132019)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: RefreshIndicator(
              color: AppTheme.secondary,
              backgroundColor: AppTheme.surface,
              onRefresh: () async {
                ref.invalidate(userProvider);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF1D2A22), Color(0xFF121814)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                            color: AppTheme.secondary.withValues(alpha: 0.85)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                    child: Row(
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.surface.withValues(alpha: 0.82),
                            border:
                                Border.all(color: AppTheme.secondary, width: 2),
                          ),
                          child: const Icon(LucideIcons.user, size: 42),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user.rpgClass.toUpperCase(),
                                  style: const TextStyle(
                                      color: AppTheme.secondary,
                                      fontWeight: FontWeight.bold)),
                              Text(
                                'Level ${user.level}',
                                style: Theme.of(context)
                                    .textTheme
                                    .displayLarge
                                    ?.copyWith(fontSize: 28),
                              ),
                              Row(
                                children: [
                                  const Icon(LucideIcons.flame,
                                      color: AppTheme.danger, size: 16),
                                  const SizedBox(width: 4),
                                  Text('${user.streakDays} Day Streak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Progress Bars
                  XpBar(currentXp: user.xp, targetXp: user.xpToNextLevel),
                  const SizedBox(height: 24),
                  HpBar(currentHp: user.hp, maxHp: user.maxHp),

                  const SizedBox(height: 40),

                  // Stats Orbs
                  Text('Attributes',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      StatOrb(
                          label: 'STR',
                          value: user.stats['STR'] ?? 0,
                          percentage: (user.stats['STR'] ?? 0) / 100),
                      StatOrb(
                          label: 'INT',
                          value: user.stats['INT'] ?? 0,
                          percentage: (user.stats['INT'] ?? 0) / 100),
                      StatOrb(
                          label: 'DIS',
                          value: user.stats['DIS'] ?? 0,
                          percentage: (user.stats['DIS'] ?? 0) / 100),
                      StatOrb(
                          label: 'CRE',
                          value: user.stats['CRE'] ?? 0,
                          percentage: (user.stats['CRE'] ?? 0) / 100),
                      StatOrb(
                          label: 'SOC',
                          value: user.stats['SOC'] ?? 0,
                          percentage: (user.stats['SOC'] ?? 0) / 100),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        );
      },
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
