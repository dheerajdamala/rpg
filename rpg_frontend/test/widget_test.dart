import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';
import 'package:rpg_frontend/data/models/shop_item.dart';
import 'package:rpg_frontend/data/models/user.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/widgets/hero_3d_viewer.dart';
import 'package:rpg_frontend/services/app_updater.dart';

void main() {
  test('QuestTask parses backend completion flags and gold reward', () {
    final quest = QuestTask.fromJson({
      'id': 'q1',
      'title': 'Test Quest',
      'goldReward': 25,
      'completed': true,
      'failed': false,
    });

    expect(quest.isCompleted, isTrue);
    expect(quest.isFailed, isFalse);
    expect(quest.goldReward, 25);
  });

  test('User parses extended RPG stats, avatarUrl, and achievements', () {
    final user = User.fromJson({
      'id': 'u1',
      'name': 'Dheeraj',
      'class': 'Mage',
      'title': 'Consistent',
      'avatarUrl': 'data:image/jpeg;base64,AAAA',
      'level': 4,
      'xp': 120,
      'totalXp': 1620,
      'weeklyXp': 350,
      'longestStreak': 12,
      'achievements': ['new_hero', 'first_quest'],
      'stats': {'strength': 10, 'intelligence': 8},
    });

    expect(user.rpgClass, 'Mage');
    expect(user.avatarUrl, startsWith('data:image/'));
    expect(user.weeklyXp, 350);
    expect(user.longestStreak, 12);
    expect(user.stats['STR'], 10);
    expect(user.stats['INT'], 8);
  });

  test('ShopItem parses rarity, modelPart, and equipped flag', () {
    final item = ShopItem.fromJson({
      'id': 'sword_fire',
      'name': 'Flame Sword',
      'slot': 'weapon',
      'rarity': 'legendary',
      'modelPart': '2H_Sword',
      'price': 2000,
      'isEquipped': true,
      'owned': true,
      'statsBonus': {'strength': 12},
    });

    expect(item.rarity, 'legendary');
    expect(item.modelPart, '2H_Sword');
    expect(item.isEquipped, isTrue);
    expect(item.isOwned, isTrue);
    expect(item.statBoosts['STR'], 12);
  });

  test('BossEvent parses live HP, myDamage, and top dealers', () {
    final boss = BossEvent.fromJson(
      {
        'id': 'boss_week_2026_53',
        'name': 'The Procrastination Dragon',
        'hp': 500,
        'currentHp': 250,
        'myDamage': 150,
        'percentHp': 50,
        'reward': {'xp': 1000, 'gold': 500},
      },
      [
        {'uid': 'u1', 'damage': 150},
      ],
    );

    expect(boss.percentHp, 50);
    expect(boss.myDamage, 150);
    expect(boss.isDefeated, isFalse);
  });

  test('heroClassToModelFile maps all 4 playable hero GLBs', () {
    expect(heroClassToModelFile('Knight'), 'Knight.glb');
    expect(heroClassToModelFile('Barbarian'), 'Barbarian.glb');
    expect(heroClassToModelFile('Mage'), 'Mage.glb');
    expect(heroClassToModelFile('Rogue'), 'Rogue_Hooded.glb');
    expect(heroClassToModelFile('Adventurer'), 'Knight.glb');
  });

  test('AppUpdateInfo detects newer semver and build numbers', () {
    const newerVersion = AppUpdateInfo(
      latestVersion: '2.0.0',
      latestBuild: 5,
      currentVersion: '1.3.0',
      currentBuild: 4,
      apkUrl: 'https://example.com/app.apk',
      notes: 'v2.0',
      cacheDir: '',
    );
    const sameBuild = AppUpdateInfo(
      latestVersion: '2.0.0',
      latestBuild: 5,
      currentVersion: '2.0.0',
      currentBuild: 5,
      apkUrl: 'https://example.com/app.apk',
      notes: 'Same',
      cacheDir: '',
    );

    expect(newerVersion.hasUpdate, isTrue);
    expect(sameBuild.hasUpdate, isFalse);
  });
}
