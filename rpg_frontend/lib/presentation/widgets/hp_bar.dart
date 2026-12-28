import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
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
            Text('HP',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: isLow ? AppTheme.danger : Colors.white,
                        fontWeight: FontWeight.bold))
                .animate(target: isLow ? 1 : 0)
                .tint(color: AppTheme.danger)
                .shake(hz: 3),
            Text('$currentHp / $maxHp',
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
                      gradient: LinearGradient(
                        colors: [
                          isLow ? AppTheme.danger : const Color(0xFFE53935),
                          isLow
                              ? const Color(0xFFFF8A80)
                              : const Color(0xFFFF5252)
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.danger.withValues(
                            alpha: isLow ? 0.8 : 0.4,
                          ),
                          blurRadius: isLow ? 12 : 6,
                          offset: const Offset(0, 0),
                        ),
                      ],
                    ),
                  )
                      .animate(
                          onPlay: (controller) =>
                              isLow ? controller.repeat(reverse: true) : null)
                      .custom(
                        duration: 1.seconds,
                        builder: (context, value, child) => isLow
                            ? Opacity(
                                opacity: 0.6 + (0.4 * value), child: child)
                            : child,
                      )
                      .animate()
                      .scaleX(
                          begin: 0,
                          end: 1,
                          duration: 600.ms,
                          curve: Curves.easeOut,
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
