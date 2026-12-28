import 'package:flutter/material.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';

/// Displays bundled painterly RPG artwork for flagship items, or a clean
/// styled emblem tile for expanded catalog items.
class ItemArtwork extends StatelessWidget {
  final String itemId;
  final String fallbackUrl;
  final IconData fallbackIcon;
  final Color accentColor;
  final BoxFit fit;

  const ItemArtwork({
    super.key,
    required this.itemId,
    required this.fallbackIcon,
    required this.accentColor,
    this.fallbackUrl = '',
    this.fit = BoxFit.cover,
  });

  static const Set<String> _bundledIds = {
    'sword_wooden',
    'sword_iron',
    'sword_fire',
    'helm_iron',
    'crown_discipline',
    'chest_leather',
    'robe_scholar',
    'boots_swift',
    'tome_wisdom',
  };

  @override
  Widget build(BuildContext context) {
    if (_bundledIds.contains(itemId)) {
      return Image.asset(
        'assets/items/$itemId.png',
        fit: fit,
        errorBuilder: (_, __, ___) => _emblem(),
      );
    }
    return _emblem();
  }

  Widget _emblem() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        gradient: RadialGradient(
          colors: [
            accentColor.withValues(alpha: 0.22),
            const Color(0xFF0E0E13),
          ],
          radius: 0.85,
        ),
      ),
      child: Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.background.withValues(alpha: 0.72),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.5),
              width: 1.4,
            ),
          ),
          child: Icon(fallbackIcon, size: 26, color: accentColor),
        ),
      ),
    );
  }
}
