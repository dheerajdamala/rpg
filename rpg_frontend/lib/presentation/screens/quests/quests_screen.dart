import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/utils/friendly_error.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';
import 'package:rpg_frontend/presentation/providers/quest_provider.dart';
import 'package:rpg_frontend/presentation/widgets/quest_card.dart';
import 'package:lucide_icons/lucide_icons.dart';

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  static const _categories = [
    'fitness',
    'study',
    'social',
    'creative',
    'chore'
  ];
  static const _difficulties = ['easy', 'medium', 'hard', 'epic'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questsAsync = ref.watch(questsProvider);

    return Scaffold(
      appBar: AppBar(
        title:
            Text('Quest Board', style: Theme.of(context).textTheme.titleLarge),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.wand2, color: AppTheme.primary),
            tooltip: 'AI Suggestions',
            onPressed: () {
              _showSuggestions(context, ref);
            },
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
        child: questsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => Center(
            child: _RetryMessage(
              message: friendlyError(err),
              onRetry: () => ref.invalidate(questsProvider),
            ),
          ),
          data: (quests) {
            if (quests.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.checkCircle,
                        size: 64, color: AppTheme.textSecondary),
                    const SizedBox(height: 16),
                    Text('All Quests Completed!',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text('Rest well, Hero, or seek out new challenges.',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: quests.length,
              itemBuilder: (context, index) {
                final quest = quests[index];
                return QuestCard(
                  quest: quest,
                  onComplete: () async {
                    final ok = await ref
                        .read(questsProvider.notifier)
                        .completeQuest(quest.id);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            Icon(ok ? LucideIcons.check : LucideIcons.alertTriangle,
                                color: Colors.white),
                            const SizedBox(width: 8),
                            Text(ok
                                ? '+${quest.xpReward} XP Gained!'
                                : 'Could not complete quest.'),
                          ],
                        ),
                        backgroundColor: ok ? AppTheme.accent : AppTheme.danger,
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  onFail: () async {
                    final ok = await ref
                        .read(questsProvider.notifier)
                        .failQuest(quest.id);
                    if (!context.mounted) return;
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
                  },
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          _showQuestSheet(context, ref);
        },
        backgroundColor: AppTheme.primary,
        icon: const Icon(LucideIcons.plus),
        label: const Text('New Quest',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _showQuestSheet(
    BuildContext context,
    WidgetRef ref, {
    QuestTask? seed,
  }) {
    final title = TextEditingController(text: seed?.title ?? '');
    final description = TextEditingController(text: seed?.description ?? '');
    var category =
        _categories.contains(seed?.category) ? seed!.category : 'chore';
    var difficulty =
        _difficulties.contains(seed?.difficulty) ? seed!.difficulty : 'medium';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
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
                          .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => category = v ?? category),
                      decoration: const InputDecoration(labelText: 'Category'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: difficulty,
                      items: _difficulties
                          .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => difficulty = v ?? difficulty),
                      decoration:
                          const InputDecoration(labelText: 'Difficulty'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(LucideIcons.plus),
                  label: const Text('Save Quest'),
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
  }

  Future<void> _showSuggestions(BuildContext context, WidgetRef ref) async {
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
                trailing: const Icon(LucideIcons.plus),
                onTap: () {
                  Navigator.pop(ctx);
                  _showQuestSheet(context, ref, seed: quest);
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
          SnackBar(content: Text('AI suggestions failed: $e')),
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
