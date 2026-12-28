import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';

class QuestCard extends StatelessWidget {
  final QuestTask quest;
  final VoidCallback onComplete;
  final VoidCallback onFail;

  const QuestCard({
    super.key,
    required this.quest,
    required this.onComplete,
    required this.onFail,
  });

  Color _getDifficultyColor() {
    switch (quest.difficulty) {
      case 'easy':
        return Colors.green;
      case 'medium':
        return Colors.blue;
      case 'hard':
        return Colors.orange;
      case 'epic':
        return AppTheme.primary;
      default:
        return Colors.grey;
    }
  }

  IconData _getCategoryIcon() {
    switch (quest.category) {
      case 'fitness':
        return LucideIcons.dumbbell;
      case 'study':
        return LucideIcons.book;
      case 'social':
        return LucideIcons.users;
      case 'creative':
        return LucideIcons.palette;
      case 'chore':
        return LucideIcons.checkSquare;
      default:
        return LucideIcons.target;
    }
  }

  @override
  Widget build(BuildContext context) {
    final diffColor = _getDifficultyColor();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Dismissible(
        key: Key(quest.id),
        background: _buildSwipeBackground(
          color: AppTheme.accent,
          icon: LucideIcons.check,
          alignment: Alignment.centerLeft,
          label: 'Complete',
        ),
        secondaryBackground: _buildSwipeBackground(
          color: AppTheme.danger,
          icon: LucideIcons.x,
          alignment: Alignment.centerRight,
          label: 'Fail (-${quest.hpPenalty} HP)',
        ),
        onDismissed: (direction) {
          if (direction == DismissDirection.startToEnd) {
            onComplete();
          } else {
            onFail();
          }
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                quest.isCompleted
                    ? AppTheme.accent.withValues(alpha: 0.1)
                    : (quest.isFailed
                        ? AppTheme.danger.withValues(alpha: 0.1)
                        : AppTheme.surfaceVariant),
                const Color(0xFF0D100C),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: quest.isCompleted
                    ? AppTheme.accent
                    : (quest.isFailed ? AppTheme.danger : Colors.transparent),
                width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon & Difficulty Indicator
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: diffColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: diffColor.withValues(alpha: 0.5)),
                ),
                child: Icon(_getCategoryIcon(), color: diffColor),
              ),
              const SizedBox(width: 16),

              // Quest Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            quest.title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  decoration:
                                      quest.isCompleted || quest.isFailed
                                          ? TextDecoration.lineThrough
                                          : null,
                                  color: quest.isCompleted
                                      ? AppTheme.accent
                                      : (quest.isFailed
                                          ? AppTheme.danger
                                          : Colors.white),
                                ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: diffColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            quest.difficulty.toUpperCase(),
                            style: TextStyle(
                                color: diffColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      quest.description,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),

                    // Rewards row
                    Row(
                      children: [
                        const Icon(LucideIcons.star,
                            size: 14, color: AppTheme.secondary),
                        const SizedBox(width: 4),
                        Text('+${quest.xpReward} XP',
                            style: const TextStyle(
                                color: AppTheme.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(width: 16),
                        const Icon(LucideIcons.clock,
                            size: 14, color: AppTheme.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimeLeft(quest.dueDate),
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12),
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
    ).animate().fadeIn(duration: 400.ms).slideY(
        begin: 0.1, end: 0, duration: 400.ms, curve: Curves.easeOutQuad);
  }

  String _formatTimeLeft(DateTime dueDate) {
    final diff = dueDate.difference(DateTime.now());
    if (diff.isNegative) return 'Overdue';
    if (diff.inDays >= 1) return '${diff.inDays}d left';
    if (diff.inHours >= 1) return '${diff.inHours}h left';
    return '${diff.inMinutes.clamp(1, 59)}m left';
  }

  Widget _buildSwipeBackground({
    required Color color,
    required IconData icon,
    required Alignment alignment,
    required String label,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: alignment,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 28),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ],
      ),
    );
  }
}
