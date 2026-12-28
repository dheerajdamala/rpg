import 'package:flutter/material.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';

class HpBar extends StatelessWidget {
  final int currentHp;
  final int maxHp;

  const HpBar({
    super.key,
    required this.currentHp,
    required this.maxHp,
  });

  @override
  Widget build(BuildContext context) {
    final double percentage =
        maxHp <= 0 ? 0.0 : (currentHp / maxHp).clamp(0.0, 1.0);
    final bool isLow = percentage <= 0.3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isLow ? 'HP  ·  LOW' : 'HP',
              style: TextStyle(
                color: isLow ? AppTheme.danger : AppTheme.textSecondary,
                fontSize: 11,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$currentHp / $maxHp',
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
            color: AppTheme.danger,
          ),
        ),
      ],
    );
  }
}
