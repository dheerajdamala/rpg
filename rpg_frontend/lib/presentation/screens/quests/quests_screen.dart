import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';
import 'package:rpg_frontend/presentation/providers/quest_provider.dart';
import 'package:rpg_frontend/presentation/widgets/quest_card.dart';

class QuestsScreen extends ConsumerStatefulWidget {
  const QuestsScreen({super.key});

  @override
  ConsumerState<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends ConsumerState<QuestsScreen> {
  static const _categories = [
    'fitness',
    'study',
    'social',
    'creative',
    'chore'
  ];
  static const _difficulties = ['easy', 'medium', 'hard', 'epic'];
  static const _diffPreview = {
    'easy': '50 XP · 10g · 0 HP · -5 on fail',
    'medium': '150 XP · 25g · +3 HP · -15 on fail',
    'hard': '300 XP · 50g · +6 HP · -25 on fail',
    'epic': '600 XP · 100g · +10 HP · -40 on fail',
  };

  String _selectedFilter = 'all';

  Future<void> _handleComplete(QuestTask quest) async {
    final res = await ref.read(questsProvider.notifier).completeQuest(quest.id);
    if (!mounted) return;
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.errorMessage ?? 'Could not complete quest.')),
      );
      return;
    }

    final parts = <String>[
      '+${res.xpEarned} XP',
      if (res.goldEarned > 0) '+${res.goldEarned}g',
      if (res.hpChange > 0) '+${res.hpChange} HP',
      if (res.bossDamage > 0)
        res.bossDefeated ? 'Boss defeated!' : 'Boss -${res.bossDamage} HP',
      if (res.leveledUp) 'Level ${res.newLevel}!',
      if (res.diminishingReturns) '50% daily cap',
    ];

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(parts.join('  ·  '))),
    );
  }

  Future<void> _handleFail(QuestTask quest) async {
    final ok = await ref.read(questsProvider.notifier).failQuest(quest.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Quest failed (-${quest.hpPenalty} HP).'
            : 'Could not update quest.'),
      ),
    );
  }

  Future<void> _handleDelete(QuestTask quest) async {
    final ok = await ref.read(questsProvider.notifier).deleteQuest(quest.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Quest abandoned.' : 'Could not delete quest.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questsAsync = ref.watch(questsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quests'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.wand2, size: 20),
            tooltip: 'AI Suggestions',
            onPressed: () => _showSuggestions(context),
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
              itemCount: _categories.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final cat = i == 0 ? 'all' : _categories[i - 1];
                final active = _selectedFilter == cat;
                return ChoiceChip(
                  label: Text(
                    cat[0].toUpperCase() + cat.substring(1),
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: active,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _selectedFilter = cat),
                );
              },
            ),
          ),
          Expanded(
            child: questsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(friendlyError(err)),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(questsProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (quests) {
                final filtered = _selectedFilter == 'all'
                    ? quests
                    : quests
                        .where((q) => q.category == _selectedFilter)
                        .toList();
                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    color: AppTheme.primary,
                    onRefresh: () =>
                        ref.read(questsProvider.notifier).refresh(),
                    child: ListView(
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.5,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(LucideIcons.checkCircle2,
                                  size: 48, color: AppTheme.textMuted),
                              const SizedBox(height: 12),
                              Text(
                                quests.isEmpty
                                    ? 'No active quests'
                                    : 'No $_selectedFilter quests',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tap + to add a quest or try AI suggestions.',
                                style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  color: AppTheme.primary,
                  onRefresh: () => ref.read(questsProvider.notifier).refresh(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                    itemCount: filtered.length,
                    itemBuilder: (_, index) {
                      final quest = filtered[index];
                      return QuestCard(
                        quest: quest,
                        onComplete: () => _handleComplete(quest),
                        onFail: () => _handleFail(quest),
                        onDelete: () => _handleDelete(quest),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showQuestSheet(context),
        backgroundColor: AppTheme.primary,
        foregroundColor: const Color(0xFF141108),
        child: const Icon(LucideIcons.plus),
      ),
    );
  }

  Future<void> _showQuestSheet(BuildContext context, {QuestTask? seed}) async {
    final title = TextEditingController(text: seed?.title ?? '');
    final description = TextEditingController(text: seed?.description ?? '');
    var category =
        _categories.contains(seed?.category) ? seed!.category : 'chore';
    var difficulty =
        _difficulties.contains(seed?.difficulty) ? seed!.difficulty : 'medium';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppTheme.border),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
              Text(seed == null ? 'New Quest' : 'Add Suggestion',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 14),
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: description,
                decoration: const InputDecoration(
                    labelText: 'Details / duration (optional)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: category,
                      items: _categories
                          .map((v) => DropdownMenuItem(
                              value: v,
                              child: Text(v[0].toUpperCase() + v.substring(1))))
                          .toList(),
                      onChanged: (v) =>
                          setSheetState(() => category = v ?? category),
                      decoration: const InputDecoration(labelText: 'Category'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: difficulty,
                      items: _difficulties
                          .map((v) => DropdownMenuItem(
                              value: v,
                              child: Text(v[0].toUpperCase() + v.substring(1))))
                          .toList(),
                      onChanged: (v) =>
                          setSheetState(() => difficulty = v ?? difficulty),
                      decoration:
                          const InputDecoration(labelText: 'Difficulty'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _diffPreview[difficulty] ?? '',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Fair play: server verifies effort tier. 15s cooldown & 10 quests/day full-reward cap.',
                style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () async {
                    if (title.text.trim().length < 3) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content:
                              Text('Title must be at least 3 characters.'),
                        ),
                      );
                      return;
                    }
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final res =
                          await ref.read(questsProvider.notifier).createQuest(
                                title: title.text.trim(),
                                description: description.text.trim(),
                                category: category,
                                difficulty: difficulty,
                              );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (res.difficultyAdjusted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text(res.message)),
                        );
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(friendlyError(e))),
                        );
                      }
                    }
                  },
                  child: const Text('Save Quest'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    title.dispose();
    description.dispose();
  }

  Future<void> _showSuggestions(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final suggestions = await ref.read(questsProvider.notifier).suggestions();
      if (context.mounted) Navigator.pop(context);
      if (!context.mounted) return;

      showModalBottomSheet(
        context: context,
        backgroundColor: AppTheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: AppTheme.border),
        ),
        builder: (ctx) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('AI Suggestions', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 10),
            ...suggestions.map(
              (quest) => ListTile(
                title: Text(quest.title),
                subtitle: Text('${quest.category} · ${quest.difficulty}'),
                trailing: const Icon(LucideIcons.plus, color: AppTheme.primary),
                onTap: () {
                  Navigator.pop(ctx);
                  _showQuestSheet(context, seed: quest);
                },
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Suggestions failed: ${friendlyError(e)}')),
        );
      }
    }
  }
}
