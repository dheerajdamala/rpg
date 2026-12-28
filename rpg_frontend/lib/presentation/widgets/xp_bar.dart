import 'package:flutter/material.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';

class XpBar extends StatelessWidget {
  final int currentXp;
  final int targetXp;

  const XpBar({
    super.key,
    required this.currentXp,
    required this.targetXp,
  });

  @override
  Widget build(BuildContext context) {
    final double percentage =
        targetXp <= 0 ? 0.0 : (currentXp / targetXp).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'XP',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$currentXp / $targetXp',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: percentage,
            minHeight: 8,
            backgroundColor: AppTheme.surfaceVariant,
            color: AppTheme.primary,
          ),
        ),
      ],
    );
  }
}
