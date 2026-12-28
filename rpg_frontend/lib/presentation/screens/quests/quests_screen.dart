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
    'easy': '50 XP • 10g • -5 HP',
    'medium': '150 XP • 25g • -15 HP',
    'hard': '300 XP • 50g • -25 HP',
    'epic': '600 XP • 100g • -40 HP',
  };

  String _selectedFilter = 'all';

  Future<void> _handleComplete(QuestTask quest) async {
    final res = await ref.read(questsProvider.notifier).completeQuest(quest.id);
    if (!mounted) return;
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not complete quest.'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }

    final parts = <String>[
      '+${res.xpEarned} XP',
      if (res.goldEarned > 0) '+${res.goldEarned}g',
      if (res.bossDamage > 0)
        res.bossDefeated
            ? 'BOSS SLAIN!'
            : 'Boss -${res.bossDamage} HP',
      if (res.leveledUp) 'LEVEL UP → ${res.newLevel}!',
    ];

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              res.leveledUp ? LucideIcons.trophy : LucideIcons.check,
              color: Colors.black,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                parts.join(' • '),
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: res.leveledUp ? AppTheme.secondary : AppTheme.accent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _handleFail(QuestTask quest) async {
    final ok = await ref.read(questsProvider.notifier).failQuest(quest.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(ok ? LucideIcons.skull : LucideIcons.alertTriangle,
                color: Colors.white),
            const SizedBox(width: 8),
            Text(ok
                ? '-${quest.hpPenalty} HP Lost!'
                : 'Could not update quest.'),
          ],
        ),
        backgroundColor: AppTheme.danger,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleDelete(QuestTask quest) async {
    final ok = await ref.read(questsProvider.notifier).deleteQuest(quest.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Quest abandoned.' : 'Could not delete quest.'),
        backgroundColor: ok ? AppTheme.surfaceVariant : AppTheme.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questsAsync = ref.watch(questsProvider);

    return Scaffold(
      appBar: AppBar(
        title:
            Text('Quest Board', style: Theme.of(context).textTheme.titleLarge),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.wand2, color: AppTheme.primary),
            tooltip: 'AI Suggestions',
            onPressed: () => _showSuggestions(context),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF070806), Color(0xFF17120C)],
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
                children: ['all', ..._categories].map((cat) {
                  final active = _selectedFilter == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        cat[0].toUpperCase() + cat.substring(1),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: active ? Colors.black : AppTheme.textPrimary,
                        ),
                      ),
                      selected: active,
                      selectedColor: AppTheme.secondary,
                      backgroundColor: AppTheme.surfaceVariant,
                      onSelected: (_) => setState(() => _selectedFilter = cat),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: questsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(
                  child: _RetryMessage(
                    message: friendlyError(err),
                    onRetry: () => ref.invalidate(questsProvider),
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
                      color: AppTheme.secondary,
                      onRefresh: () =>
                          ref.read(questsProvider.notifier).refresh(),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.55,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(LucideIcons.checkCircle,
                                    size: 64, color: AppTheme.textSecondary),
                                const SizedBox(height: 16),
                                Text(
                                  quests.isEmpty
                                      ? 'All Quests Completed!'
                                      : 'No $_selectedFilter quests right now.',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tap + New Quest or try AI Suggestions.',
                                  style:
                                      Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return RefreshIndicator(
                    color: AppTheme.secondary,
                    onRefresh: () =>
                        ref.read(questsProvider.notifier).refresh(),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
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
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showQuestSheet(context),
        backgroundColor: AppTheme.primary,
        icon: const Icon(LucideIcons.plus, color: Colors.white),
        label: const Text('New Quest',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(seed == null ? 'New Quest' : 'Add Suggestion',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Description'),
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
                  const SizedBox(width: 12),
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
                'Base reward: ${_diffPreview[difficulty] ?? ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.secondary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary),
                  icon: const Icon(LucideIcons.plus, color: Colors.white),
                  label: const Text('Save Quest',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    if (title.text.trim().isEmpty) return;
                    await ref.read(questsProvider.notifier).createQuest(
                          title: title.text.trim(),
                          description: description.text.trim(),
                          category: category,
                          difficulty: difficulty,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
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
        builder: (ctx) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('AI Suggestions', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...suggestions.map(
              (quest) => ListTile(
                title: Text(quest.title),
                subtitle: Text('${quest.category} • ${quest.difficulty}'),
                trailing: const Icon(LucideIcons.plus, color: AppTheme.accent),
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
          SnackBar(content: Text('AI suggestions failed: ${friendlyError(e)}')),
        );
      }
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
