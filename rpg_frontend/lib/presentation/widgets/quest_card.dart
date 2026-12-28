import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';

class QuestCard extends StatelessWidget {
  final QuestTask quest;
  final VoidCallback onComplete;
  final VoidCallback onFail;
  final VoidCallback? onDelete;

  const QuestCard({
    super.key,
    required this.quest,
    required this.onComplete,
    required this.onFail,
    this.onDelete,
  });

  Color _diffColor() {
    switch (quest.difficulty) {
      case 'easy':
        return AppTheme.accent;
      case 'medium':
        return const Color(0xFF60A5FA);
      case 'hard':
        return const Color(0xFFF59E0B);
      case 'epic':
        return AppTheme.primary;
      default:
        return AppTheme.textSecondary;
    }
  }

  IconData _categoryIcon() {
    switch (quest.category) {
      case 'fitness':
        return LucideIcons.dumbbell;
      case 'study':
        return LucideIcons.book;
      case 'social':
        return LucideIcons.users;
      case 'creative':
        return LucideIcons.palette;
      default:
        return LucideIcons.checkSquare;
    }
  }

  @override
  Widget build(BuildContext context) {
    final diffColor = _diffColor();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Icon(_categoryIcon(), color: diffColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            quest.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: diffColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            quest.difficulty.toUpperCase(),
                            style: TextStyle(
                              color: diffColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (quest.description.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        quest.description,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(
                      '+${quest.xpReward} XP',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (quest.goldReward > 0)
                      Text(
                        '+${quest.goldReward}g',
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    Text(
                      _formatTimeLeft(quest.dueDate),
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Abandon',
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  icon: const Icon(LucideIcons.trash2,
                      size: 15, color: AppTheme.textMuted),
                  onPressed: onDelete,
                ),
              IconButton(
                tooltip: 'Mark failed',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: const Icon(LucideIcons.xCircle,
                    size: 18, color: AppTheme.danger),
                onPressed: onFail,
              ),
              IconButton(
                tooltip: 'Complete',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: const Icon(LucideIcons.checkCircle2,
                    size: 19, color: AppTheme.accent),
                onPressed: onComplete,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTimeLeft(DateTime dueDate) {
    final diff = dueDate.difference(DateTime.now());
    if (diff.isNegative) return 'Overdue';
    if (diff.inDays >= 1) return '${diff.inDays}d left';
    if (diff.inHours >= 1) return '${diff.inHours}h left';
    return '${diff.inMinutes.clamp(1, 59)}m left';
  }
}
