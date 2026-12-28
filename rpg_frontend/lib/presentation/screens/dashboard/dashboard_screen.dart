import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/data/models/user.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';
import 'package:rpg_frontend/presentation/providers/quest_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/presentation/widgets/hp_bar.dart';
import 'package:rpg_frontend/presentation/widgets/stat_orb.dart';
import 'package:rpg_frontend/presentation/widgets/user_avatar.dart';
import 'package:rpg_frontend/presentation/widgets/xp_bar.dart';
import 'package:rpg_frontend/services/app_updater.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  static const _classes = ['Knight', 'Barbarian', 'Mage', 'Rogue'];
  bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_updateChecked || !mounted) return;
      _updateChecked = true;
      AppUpdater.checkAndPrompt(context, showUpToDateMessage: false);
    });
  }

  Future<void> _showEditProfile(User user) async {
    final nameCtrl = TextEditingController(text: user.name);
    var selectedClass =
        _classes.contains(user.rpgClass) ? user.rpgClass : 'Knight';
    var avatarDataUri = user.avatarUrl;
    var saving = false;
    final picker = ImagePicker();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppTheme.border),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> pickPhoto(ImageSource source) async {
            try {
              final img = await picker.pickImage(
                source: source,
                maxWidth: 256,
                maxHeight: 256,
                imageQuality: 72,
              );
              if (img == null) return;
              final bytes = await img.readAsBytes();
              final uri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
              setSheetState(() => avatarDataUri = uri);
            } catch (e) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text('Could not pick photo: $e')),
                );
              }
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit Profile',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 16),
                Row(
                  children: [
                    UserAvatar(
                      avatarUrl: avatarDataUri,
                      size: 68,
                      borderColor: AppTheme.primary,
                      borderWidth: 2,
                    ),
                    const SizedBox(width: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => pickPhoto(ImageSource.gallery),
                          icon: const Icon(LucideIcons.image, size: 16),
                          label: const Text('Gallery'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => pickPhoto(ImageSource.camera),
                          icon: const Icon(LucideIcons.camera, size: 16),
                          label: const Text('Camera'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  maxLength: 30,
                  decoration: const InputDecoration(
                    labelText: 'Hero Name',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'HERO CLASS (CHANGES 3D MODEL)',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.9,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _classes.map((cls) {
                    final active = selectedClass == cls;
                    return ChoiceChip(
                      label: Text(cls),
                      selected: active,
                      onSelected: (_) =>
                          setSheetState(() => selectedClass = cls),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final clean = nameCtrl.text.trim();
                            if (clean.length < 2) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Name must be at least 2 characters.'),
                                ),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            try {
                              await ref
                                  .read(userRepositoryProvider)
                                  .updateProfile(
                                    name: clean,
                                    rpgClass: selectedClass,
                                    avatarUrl: avatarDataUri,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              setSheetState(() => saving = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(friendlyError(e))),
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save Changes'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    nameCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userProvider);
    final activeQuestCount = ref.watch(questsProvider).value?.length ?? 0;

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

        final stats = user.stats;
        const statKeys = ['STR', 'INT', 'DIS', 'CRE', 'SOC'];
        final maxStatVal = statKeys
            .map((k) => stats[k] ?? 0)
            .fold<int>(20, (a, b) => a > b ? a : b)
            .toDouble();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Overview'),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                      '${user.gold}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.system_update_outlined, size: 20),
                tooltip: 'Check for Updates',
                onPressed: () => AppUpdater.checkAndPrompt(context),
              ),
              IconButton(
                icon: const Icon(LucideIcons.logOut,
                    color: AppTheme.textSecondary, size: 20),
                tooltip: 'Sign Out',
                onPressed: () {
                  ref.read(authControllerProvider.notifier).signOut();
                },
              ),
            ],
          ),
          body: RefreshIndicator(
            color: AppTheme.primary,
            backgroundColor: AppTheme.surface,
            onRefresh: () async {
              ref.invalidate(userProvider);
              ref.invalidate(questsProvider);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Hero Identity Card ────────────────────────────────────
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showEditProfile(user),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            avatarUrl: user.avatarUrl,
                            size: 62,
                            borderColor: AppTheme.primary,
                            borderWidth: 1.8,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        user.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(LucideIcons.pencil,
                                        size: 13,
                                        color: AppTheme.textMuted),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Level ${user.level} · ${user.rpgClass}',
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(LucideIcons.flame,
                                        size: 13, color: AppTheme.danger),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${user.streakDays} day streak',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Vitals Card ───────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      children: [
                        XpBar(currentXp: user.xp, targetXp: user.xpToNextLevel),
                        const SizedBox(height: 14),
                        HpBar(currentHp: user.hp, maxHp: user.maxHp),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Summary Row ───────────────────────────────────────────
                  Row(
                    children: [
                      Expanded(
                          child: _MetricTile(
                              label: 'ACTIVE', value: '$activeQuestCount')),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _MetricTile(
                              label: 'WEEK XP', value: '${user.weeklyXp}')),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _MetricTile(
                              label: 'BEST', value: '${user.longestStreak}d')),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _MetricTile(
                              label: 'TOTAL XP', value: '${user.totalXp}')),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── Attributes ────────────────────────────────────────────
                  const Text(
                    'ATTRIBUTES',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: statKeys.map((k) {
                      final v = stats[k] ?? 0;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: StatOrb(
                              label: k,
                              value: v,
                              percentage: maxStatVal > 0 ? v / maxStatVal : 0,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 165,
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: maxStatVal + 5,
                        barTouchData: BarTouchData(enabled: true),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, _) {
                                final idx = value.toInt();
                                if (idx < 0 || idx >= statKeys.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    statKeys[idx],
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        barGroups: List.generate(statKeys.length, (i) {
                          final val = (stats[statKeys[i]] ?? 0).toDouble();
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: val,
                                width: 22,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4)),
                                color: AppTheme.primary,
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),

                  if (user.achievements.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      'ACHIEVEMENTS',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: user.achievements
                          .take(12)
                          .map((a) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppTheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppTheme.border),
                                ),
                                child: Text(
                                  a.replaceAll('_', ' '),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              letterSpacing: 0.7,
              color: AppTheme.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
