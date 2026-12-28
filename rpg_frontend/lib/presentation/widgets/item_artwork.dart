import 'package:flutter/material.dart';

/// Resolves bundled local dark-fantasy item artwork for known RPG item IDs.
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
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    if (fallbackUrl.isNotEmpty) {
      return Image.network(
        fallbackUrl,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Center(
        child: Icon(fallbackIcon, size: 42, color: accentColor),
      );
}
