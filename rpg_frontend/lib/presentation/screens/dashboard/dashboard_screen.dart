import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/auth_provider.dart';
import 'package:rpg_frontend/presentation/providers/quest_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/presentation/widgets/hp_bar.dart';
import 'package:rpg_frontend/presentation/widgets/stat_orb.dart';
import 'package:rpg_frontend/presentation/widgets/xp_bar.dart';
import 'package:rpg_frontend/services/app_updater.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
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
            centerTitle: false,
            title: Text(
              user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.monetization_on,
                        color: AppTheme.secondary, size: 18),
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
                ref.invalidate(questsProvider);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Hero Card ───────────────────────────────────────────
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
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
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black,
                              border: Border.all(
                                  color: AppTheme.secondary, width: 2),
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/images/rpg_logo.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${user.title.toUpperCase()} • ${user.rpgClass.toUpperCase()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.secondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                  ),
                                ),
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
                                    Text(
                                      '${user.streakDays} Day Streak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Quick Summary Metrics ───────────────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: _MiniMetric(
                            label: 'ACTIVE',
                            value: '$activeQuestCount',
                            icon: LucideIcons.target,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniMetric(
                            label: 'WEEK XP',
                            value: '${user.weeklyXp}',
                            icon: LucideIcons.trendingUp,
                            color: AppTheme.accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniMetric(
                            label: 'BEST',
                            value: '${user.longestStreak}d',
                            icon: LucideIcons.award,
                            color: AppTheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MiniMetric(
                            label: 'TOTAL XP',
                            value: '${user.totalXp}',
                            icon: LucideIcons.star,
                            color: Colors.lightBlueAccent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // ── Progress Bars ───────────────────────────────────────
                    XpBar(currentXp: user.xp, targetXp: user.xpToNextLevel),
                    const SizedBox(height: 20),
                    HpBar(currentHp: user.hp, maxHp: user.maxHp),
                    const SizedBox(height: 28),

                    // ── Attributes Orbs ─────────────────────────────────────
                    Text('Attributes',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 14),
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
                    const SizedBox(height: 24),

                    // ── Radar / Attribute Balance Chart (fl_chart) ──────────
                    Container(
                      height: 190,
                      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppTheme.secondary.withValues(alpha: 0.2)),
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
                                        fontSize: 11,
                                        color: AppTheme.textSecondary,
                                        fontWeight: FontWeight.bold,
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
                                  width: 24,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(6)),
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppTheme.primary,
                                      AppTheme.accent,
                                    ],
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),

                    if (user.achievements.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('Achievements',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: user.achievements
                            .map((a) => Chip(
                                  avatar: const Icon(LucideIcons.trophy,
                                      size: 14, color: AppTheme.secondary),
                                  label: Text(
                                    a.replaceAll('_', ' '),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  backgroundColor: AppTheme.surfaceVariant,
                                  side: BorderSide(
                                      color: AppTheme.secondary
                                          .withValues(alpha: 0.35)),
                                ))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 20),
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

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: color,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              letterSpacing: 0.8,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.bold,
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
