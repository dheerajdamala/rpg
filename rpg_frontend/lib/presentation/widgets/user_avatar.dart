import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';

/// Displays a hero profile picture from a base64 data URI, network URL,
/// or falls back cleanly to the app's RPG emblem.
class UserAvatar extends StatelessWidget {
  final String avatarUrl;
  final double size;
  final Color borderColor;
  final double borderWidth;

  const UserAvatar({
    super.key,
    required this.avatarUrl,
    this.size = 56,
    this.borderColor = AppTheme.border,
    this.borderWidth = 1.5,
  });

  Uint8List? _decodeDataUri(String url) {
    if (!url.startsWith('data:image/')) return null;
    final comma = url.indexOf(',');
    if (comma == -1) return null;
    try {
      return base64Decode(url.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decodeDataUri(avatarUrl);
    Widget inner;
    if (bytes != null) {
      inner = Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _logo(),
      );
    } else if (avatarUrl.startsWith('http')) {
      inner = Image.network(
        avatarUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _logo(),
      );
    } else {
      inner = _logo();
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.surfaceVariant,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: ClipOval(child: inner),
    );
  }

  Widget _logo() => Image.asset(
        'assets/images/rpg_logo.png',
        fit: BoxFit.cover,
      );
}
