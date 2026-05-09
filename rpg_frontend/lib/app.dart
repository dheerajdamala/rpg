import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/core/router/app_router.dart';

class RealLifeRpgApp extends ConsumerWidget {
  const RealLifeRpgApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Real Life RPG',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}
