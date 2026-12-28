import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';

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
            content: Text('Weekly Boss summoned! Complete quests to deal damage.'),
            backgroundColor: AppTheme.accent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyError(e)),
            backgroundColor: AppTheme.danger,
          ),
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
        title: const Text('Arena & Raid'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(LucideIcons.refreshCw, size: 20),
            onPressed: _refreshAll,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF070806), Color(0xFF1A1010)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: RefreshIndicator(
          color: AppTheme.secondary,
          backgroundColor: AppTheme.surface,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              // ── Weekly Boss Card ──────────────────────────────────────────
              bossAsync.when(
                loading: () => const _SectionCard(
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => _SectionCard(
                  child: Text('Could not load boss: ${friendlyError(e)}',
                      style: const TextStyle(color: AppTheme.textSecondary)),
                ),
                data: (boss) => boss == null
                    ? _NoBossCard(summoning: _summoning, onSummon: _summonBoss)
                    : _BossCard(boss: boss),
              ),
              const SizedBox(height: 16),

              // ── My Rank Summary Banner ────────────────────────────────────
              rankAsync.maybeWhen(
                data: (rank) => _SectionCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: _RankStat(
                          label: 'ALL-TIME RANK',
                          value: '#${rank.allTimeRank}',
                          color: AppTheme.secondary,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        color: AppTheme.textSecondary.withValues(alpha: 0.2),
                      ),
                      Expanded(
                        child: _RankStat(
                          label: 'WEEKLY RANK',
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
              const SizedBox(height: 16),

              // ── Leaderboard Section ───────────────────────────────────────
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hall of Heroes',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(
                                value: true,
                                label: Text('This Week'),
                                icon: Icon(LucideIcons.calendar, size: 14),
                              ),
                              ButtonSegment(
                                value: false,
                                label: Text('All Time'),
                                icon: Icon(LucideIcons.crown, size: 14),
                              ),
                            ],
                            selected: {_showWeekly},
                            onSelectionChanged: (sel) {
                              setState(() => _showWeekly = sel.first);
                            },
                            style: ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              backgroundColor:
                                  WidgetStateProperty.resolveWith((states) {
                                if (states.contains(WidgetState.selected)) {
                                  return AppTheme.secondary;
                                }
                                return AppTheme.surface;
                              }),
                              foregroundColor:
                                  WidgetStateProperty.resolveWith((states) {
                                if (states.contains(WidgetState.selected)) {
                                  return Colors.black;
                                }
                                return AppTheme.textSecondary;
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    leaderboardAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => Text(friendlyError(e),
                          style:
                              const TextStyle(color: AppTheme.textSecondary)),
                      data: (entries) {
                        if (entries.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'No heroes on the board yet. Complete a quest to claim #1!',
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          );
                        }
                        return Column(
                          children: entries.take(15).map((entry) {
                            final isMe = entry.uid == currentUid;
                            final medalColor = entry.rank == 1
                                ? const Color(0xFFFFD700)
                                : entry.rank == 2
                                    ? const Color(0xFFC0C0C0)
                                    : entry.rank == 3
                                        ? const Color(0xFFCD7F32)
                                        : AppTheme.textSecondary;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? AppTheme.primary.withValues(alpha: 0.22)
                                    : AppTheme.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isMe
                                      ? AppTheme.accent
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 30,
                                    child: Text(
                                      '#${entry.rank}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: medalColor,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isMe
                                              ? '${entry.name} (You)'
                                              : entry.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          'Lvl ${entry.level} • ${entry.title}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${entry.xp} XP',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.secondary,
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
              const SizedBox(height: 16),

              // ── AI Habit Coach Report ─────────────────────────────────────
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.wand2,
                            color: AppTheme.accent, size: 20),
                        const SizedBox(width: 8),
                        Text('AI Habit Coach',
                            style: Theme.of(context).textTheme.titleLarge),
                      ],
                    ),
                    const SizedBox(height: 10),
                    reportAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (_, __) => const Text(
                        'AI Habit Coach is taking a short rest. Pull down to retry.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                      data: (report) => Text(
                        report.replaceAll('**', '').replaceAll('## ', '\n'),
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.secondary.withValues(alpha: 0.2)),
      ),
      child: child,
    );
  }
}

class _RankStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _RankStat(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 1.1,
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.bold,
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
    return _SectionCard(
      child: Column(
        children: [
          const Icon(LucideIcons.skull, size: 42, color: AppTheme.danger),
          const SizedBox(height: 10),
          Text('No Active Weekly Boss',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
            'Summon this week\'s raid boss so every completed quest deals bonus damage toward huge XP & Gold rewards!',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: summoning ? null : onSummon,
            icon: summoning
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(LucideIcons.flame, color: Colors.white),
            label: Text(
              summoning ? 'Summoning...' : 'Summon Weekly Boss',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          colors: boss.isDefeated
              ? [const Color(0xFF153224), AppTheme.surfaceVariant]
              : [const Color(0xFF3A1210), const Color(0xFF1C1414)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: boss.isDefeated ? AppTheme.accent : AppTheme.danger,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                boss.isDefeated ? LucideIcons.trophy : LucideIcons.flame,
                color: boss.isDefeated ? AppTheme.accent : AppTheme.danger,
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      boss.isDefeated ? 'BOSS DEFEATED' : 'WEEKLY RAID BOSS',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.bold,
                        color: boss.isDefeated
                            ? AppTheme.accent
                            : AppTheme.danger,
                      ),
                    ),
                    Text(
                      boss.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            boss.description,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'HP: ${boss.currentHp} / ${boss.hp}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(
                '${boss.percentHp}%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: boss.isDefeated ? AppTheme.accent : AppTheme.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 12,
              backgroundColor: AppTheme.background,
              color: boss.isDefeated ? AppTheme.accent : AppTheme.danger,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(LucideIcons.star, size: 14, color: AppTheme.secondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Reward: ${boss.rewardXp} XP  •  ${boss.rewardGold}g',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (boss.topDealers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Top damage dealt: ${boss.topDealers.first.damage} DMG',
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}
