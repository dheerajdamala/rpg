import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/presentation/widgets/user_avatar.dart';

class ArenaScreen extends ConsumerStatefulWidget {
  const ArenaScreen({super.key});

  @override
  ConsumerState<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends ConsumerState<ArenaScreen> {
  bool _showWeekly = true;
  bool _summoning = false;

  Future<void> _refreshAll() async {
    ref.invalidate(bossEventProvider);
    ref.invalidate(weeklyLeaderboardProvider);
    ref.invalidate(allTimeLeaderboardProvider);
    ref.invalidate(myRankProvider);
    ref.invalidate(behaviorReportProvider);
  }

  Future<void> _summonBoss() async {
    setState(() => _summoning = true);
    try {
      await ref.read(summonBossActionProvider)();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Weekly boss summoned. Complete quests to deal damage.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _summoning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bossAsync = ref.watch(bossEventProvider);
    final rankAsync = ref.watch(myRankProvider);
    final leaderboardAsync = ref.watch(
      _showWeekly ? weeklyLeaderboardProvider : allTimeLeaderboardProvider,
    );
    final reportAsync = ref.watch(behaviorReportProvider);
    final currentUid = ref.watch(userProvider).value?.id ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Arena'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: _refreshAll,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        backgroundColor: AppTheme.surface,
        onRefresh: _refreshAll,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            bossAsync.when(
              loading: () => const _Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (e, _) => _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Weekly Boss Unavailable',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(friendlyError(e),
                        style: const TextStyle(color: AppTheme.textSecondary)),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _summonBoss,
                      icon: const Icon(LucideIcons.flame, size: 16),
                      label: const Text('Try Summoning Boss'),
                    ),
                  ],
                ),
              ),
              data: (boss) => boss == null
                  ? _NoBossCard(summoning: _summoning, onSummon: _summonBoss)
                  : _BossCard(boss: boss),
            ),
            const SizedBox(height: 12),
            rankAsync.maybeWhen(
              data: (rank) => _Card(
                child: Row(
                  children: [
                    Expanded(
                      child: _RankCell(
                        label: 'ALL-TIME',
                        value: '#${rank.allTimeRank}',
                        color: AppTheme.primary,
                      ),
                    ),
                    Container(width: 1, height: 32, color: AppTheme.border),
                    Expanded(
                      child: _RankCell(
                        label: 'THIS WEEK',
                        value: rank.weeklyRank != null
                            ? '#${rank.weeklyRank}'
                            : '—',
                        color: AppTheme.accent,
                      ),
                    ),
                  ],
                ),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
            const SizedBox(height: 12),
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LEADERBOARD',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('This Week')),
                        ButtonSegment(value: false, label: Text('All Time')),
                      ],
                      selected: {_showWeekly},
                      onSelectionChanged: (sel) =>
                          setState(() => _showWeekly = sel.first),
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        backgroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          return states.contains(WidgetState.selected)
                              ? AppTheme.primary
                              : AppTheme.surfaceVariant;
                        }),
                        foregroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          return states.contains(WidgetState.selected)
                              ? const Color(0xFF141108)
                              : AppTheme.textSecondary;
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  leaderboardAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Text(friendlyError(e),
                        style: const TextStyle(color: AppTheme.textSecondary)),
                    data: (entries) {
                      if (entries.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            'No ranked heroes yet. Complete a quest to claim #1.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                        );
                      }
                      return Column(
                        children: entries.take(15).map((entry) {
                          final isMe = entry.uid == currentUid;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? AppTheme.primary.withValues(alpha: 0.12)
                                  : AppTheme.surfaceVariant,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isMe
                                    ? AppTheme.primary.withValues(alpha: 0.6)
                                    : AppTheme.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '#${entry.rank}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                      color: entry.rank <= 3
                                          ? AppTheme.primary
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                                UserAvatar(
                                  avatarUrl: entry.avatarUrl,
                                  size: 32,
                                  borderColor: AppTheme.border,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isMe
                                            ? '${entry.name} (You)'
                                            : entry.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        'Lvl ${entry.level} · ${entry.title}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${entry.xp} XP',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'HABIT COACH',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  reportAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(14),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, __) => const Text(
                      'Habit Coach is unavailable right now. Pull down to retry.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    data: (report) => Text(
                      report.replaceAll('**', '').replaceAll('## ', '\n'),
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: child,
    );
  }
}

class _RankCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _RankCell(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 0.9,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}

class _NoBossCard extends StatelessWidget {
  final bool summoning;
  final VoidCallback onSummon;
  const _NoBossCard({required this.summoning, required this.onSummon});

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'WEEKLY RAID BOSS',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: AppTheme.danger,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'No active boss this week',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Summon a boss so every completed quest deals raid damage toward bonus XP and gold.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: summoning ? null : onSummon,
              icon: const Icon(LucideIcons.flame, size: 17),
              label: Text(summoning ? 'Summoning...' : 'Summon Weekly Boss'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BossCard extends StatelessWidget {
  final BossEvent boss;
  const _BossCard({required this.boss});

  @override
  Widget build(BuildContext context) {
    final pct = (boss.percentHp / 100.0).clamp(0.0, 1.0);
    final accent = boss.isDefeated ? AppTheme.accent : AppTheme.danger;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            boss.isDefeated ? 'RAID CLEARED' : 'WEEKLY RAID BOSS',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            boss.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            boss.description,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${boss.currentHp} / ${boss.hp} HP',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              Text(
                '${boss.percentHp}%',
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 12, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 10,
              backgroundColor: AppTheme.surfaceVariant,
              color: accent,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              Text(
                'Reward: ${boss.rewardXp} XP · ${boss.rewardGold}g',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Your damage: ${boss.myDamage}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
