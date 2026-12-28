import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'dart:math';

class StatOrb extends StatelessWidget {
  final String label;
  final int value;
  final double percentage; // 0.0 to 1.0 (relative to max stat)

  const StatOrb({
    super.key,
    required this.label,
    required this.value,
    required this.percentage,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 64,
          width: 64,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Background Track
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.surfaceVariant,
                  border: Border.all(color: Colors.black26, width: 2),
                ),
              ),

              // Progress Arc
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: percentage.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 1200),
                curve: Curves.easeOutCubic,
                builder: (context, val, child) {
                  return CustomPaint(
                    size: const Size(64, 64),
                    painter: _OrbPainter(val),
                  );
                },
              ),

              // Value Text
              Text(
                value.toString(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    shadows: [
                      const Shadow(
                          color: Colors.black,
                          blurRadius: 4,
                          offset: Offset(1, 1))
                    ]),
              ).animate().fadeIn(duration: 800.ms).scale(),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
        ),
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  final double percentage;

  _OrbPainter(this.percentage);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..shader = const SweepGradient(
        colors: [AppTheme.accent, Color(0xFF00BFFF)],
        startAngle: -pi / 2,
        endAngle: 3 * pi / 2,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3; // Subtract half stroke width

    // Draw from top (-pi / 2)
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * percentage,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) {
    return oldDelegate.percentage != percentage;
  }
}
