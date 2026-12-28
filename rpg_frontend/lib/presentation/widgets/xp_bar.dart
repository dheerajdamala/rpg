import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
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
            Text('XP',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppTheme.secondary, fontWeight: FontWeight.bold)),
            Text('$currentXp / $targetXp',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 14,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.surfaceVariant,
            borderRadius: BorderRadius.circular(7),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    width: constraints.maxWidth * percentage,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, Color(0xFFB066FF)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.6),
                          blurRadius: 8,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  ).animate().scaleX(
                      begin: 0,
                      end: 1,
                      duration: 800.ms,
                      curve: Curves.easeOutBack,
                      alignment: Alignment.centerLeft),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
