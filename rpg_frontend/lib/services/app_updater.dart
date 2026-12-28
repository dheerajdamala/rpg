import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';

class AppUpdateInfo {
  final String latestVersion;
  final int latestBuild;
  final String currentVersion;
  final int currentBuild;
  final String apkUrl;
  final String notes;
  final String cacheDir;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.currentVersion,
    required this.currentBuild,
    required this.apkUrl,
    required this.notes,
    required this.cacheDir,
  });

  bool get hasUpdate {
    if (apkUrl.isEmpty) return false;
    final cmp = _compareSemver(latestVersion, currentVersion);
    if (cmp > 0) return true;
    if (cmp == 0 && latestBuild > currentBuild) return true;
    return false;
  }

  static int _compareSemver(String a, String b) {
    final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }
}

class AppUpdater {
  static const _channel = MethodChannel('com.realliferpg.app_updater');

  static const _defaultApiBase = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://rpg-backend-kk4r.onrender.com/api',
  );

  static Future<AppUpdateInfo?> checkForUpdate() async {
    if (!Platform.isAndroid) return null;

    final info = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
    final currentVersion = (info?['versionName'] as String?) ?? '1.0.0';
    final currentBuild = (info?['versionCode'] as int?) ?? 1;
    final cacheDir = (info?['cacheDir'] as String?) ?? '';

    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ));

    final response = await dio.get('$_defaultApiBase/app/version');
    final data = Map<String, dynamic>.from(response.data ?? {});

    return AppUpdateInfo(
      latestVersion: (data['version'] as String?) ?? currentVersion,
      latestBuild: (data['buildNumber'] as num?)?.toInt() ?? currentBuild,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      apkUrl: (data['apkUrl'] as String?) ?? '',
      notes: (data['notes'] as String?) ?? 'Bug fixes and improvements.',
      cacheDir: cacheDir,
    );
  }

  static Future<void> checkAndPrompt(
    BuildContext context, {
    bool showUpToDateMessage = true,
  }) async {
    if (!Platform.isAndroid) {
      if (showUpToDateMessage && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('In-app APK updates are Android only.')),
        );
      }
      return;
    }

    try {
      final update = await checkForUpdate();
      if (!context.mounted || update == null) return;

      if (!update.hasUpdate) {
        if (showUpToDateMessage) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You\'re up to date (v${update.currentVersion}+${update.currentBuild}).',
              ),
              backgroundColor: AppTheme.primary,
            ),
          );
        }
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => _UpdateDialog(info: update),
      );
    } catch (e) {
      if (showUpToDateMessage && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not check for updates: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  static Future<void> downloadAndInstall(
    AppUpdateInfo info, {
    required void Function(double progress) onProgress,
  }) async {
    final updatesDir = Directory('${info.cacheDir}/updates');
    if (!updatesDir.existsSync()) {
      updatesDir.createSync(recursive: true);
    }
    final apkFile = File('${updatesDir.path}/real-life-rpg-latest.apk');
    if (apkFile.existsSync()) {
      apkFile.deleteSync();
    }

    final dio = Dio(BaseOptions(
      followRedirects: true,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(minutes: 5),
    ));

    await dio.download(
      info.apkUrl,
      apkFile.path,
      onReceiveProgress: (received, total) {
        if (total > 0) {
          onProgress(received / total);
        }
      },
    );

    await _channel.invokeMethod('installApk', {'path': apkFile.path});
  }
}

class _UpdateDialog extends StatefulWidget {
  final AppUpdateInfo info;
  const _UpdateDialog({required this.info});

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double _progress = 0;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });

    try {
      await AppUpdater.downloadAndInstall(
        widget.info,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0.0, 1.0));
        },
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = 'Update failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    return AlertDialog(
      backgroundColor: AppTheme.surfaceVariant,
      title: Text(
        'Update Available: v${info.latestVersion}',
        style: const TextStyle(color: AppTheme.secondary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Installed: v${info.currentVersion}+${info.currentBuild}  →  New: v${info.latestVersion}+${info.latestBuild}',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          Text(info.notes, style: const TextStyle(color: AppTheme.textPrimary)),
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _progress > 0 ? _progress : null,
              color: AppTheme.accent,
              backgroundColor: AppTheme.surface,
            ),
            const SizedBox(height: 8),
            Text(
              'Downloading update... ${(_progress * 100).round()}%',
              style: const TextStyle(fontSize: 12, color: AppTheme.accent),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: const TextStyle(fontSize: 12, color: AppTheme.danger)),
          ],
        ],
      ),
      actions: [
        if (!_downloading)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          onPressed: _downloading ? null : _startUpdate,
          child: Text(
            _downloading ? 'Downloading...' : 'Update Now',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
