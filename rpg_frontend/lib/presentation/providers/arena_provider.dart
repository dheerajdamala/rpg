import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/services/api_client.dart';

class LeaderboardEntry {
  final int rank;
  final String uid;
  final String name;
  final int level;
  final int xp;
  final String title;
  final String avatarUrl;

  const LeaderboardEntry({
    required this.rank,
    required this.uid,
    required this.name,
    required this.level,
    required this.xp,
    this.title = 'Adventurer',
    this.avatarUrl = '',
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      uid: (json['uid'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Hero',
      level: (json['level'] as num?)?.toInt() ?? 1,
      xp: ((json['xpEarned'] ?? json['totalXp']) as num?)?.toInt() ?? 0,
      title: (json['title'] as String?) ??
          (json['class'] as String?) ??
          'Adventurer',
      avatarUrl: (json['avatarUrl'] as String?) ?? '',
    );
  }
}

class BossDealer {
  final String uid;
  final int damage;

  const BossDealer({required this.uid, required this.damage});
}

class BossEvent {
  final String id;
  final String name;
  final String description;
  final int hp;
  final int currentHp;
  final int myDamage;
  final int percentHp;
  final int rewardXp;
  final int rewardGold;
  final String endsAt;
  final List<BossDealer> topDealers;

  const BossEvent({
    required this.id,
    required this.name,
    required this.description,
    required this.hp,
    required this.currentHp,
    this.myDamage = 0,
    required this.percentHp,
    required this.rewardXp,
    required this.rewardGold,
    required this.endsAt,
    required this.topDealers,
  });

  bool get isDefeated => currentHp <= 0;

  factory BossEvent.fromJson(
    Map<String, dynamic> boss,
    List<dynamic> topDealersRaw,
  ) {
    final reward = Map<String, dynamic>.from(boss['reward'] ?? {});
    final maxHp = (boss['hp'] as num?)?.toInt() ?? 100;
    final curHp = (boss['currentHp'] as num?)?.toInt() ?? maxHp;
    return BossEvent(
      id: (boss['id'] as String?) ?? '',
      name: (boss['name'] as String?) ?? 'Weekly Boss',
      description: (boss['description'] as String?) ?? '',
      hp: maxHp,
      currentHp: curHp,
      myDamage: (boss['myDamage'] as num?)?.toInt() ?? 0,
      percentHp: (boss['percentHp'] as num?)?.toInt() ??
          (maxHp > 0 ? ((curHp / maxHp) * 100).round().clamp(0, 100) : 0),
      rewardXp: (reward['xp'] as num?)?.toInt() ?? 0,
      rewardGold: (reward['gold'] as num?)?.toInt() ?? 0,
      endsAt: (boss['endsAt'] as String?) ?? '',
      topDealers: topDealersRaw
          .map((e) => Map<String, dynamic>.from(e))
          .map((m) => BossDealer(
                uid: (m['uid'] as String?) ?? '',
                damage: (m['damage'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
    );
  }
}

class MyRankInfo {
  final int allTimeRank;
  final int? weeklyRank;
  final int? weeklyTotal;

  const MyRankInfo({
    required this.allTimeRank,
    this.weeklyRank,
    this.weeklyTotal,
  });
}

class UploadedOutfitSummary {
  final String id;
  final String name;
  final String description;
  final List<String> tags;
  final Map<String, int> statBoosts;

  const UploadedOutfitSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.tags,
    required this.statBoosts,
  });

  factory UploadedOutfitSummary.fromJson(Map<String, dynamic> json) {
    return UploadedOutfitSummary(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? 'Outfit',
      description: (json['aiDescription'] as String?) ?? '',
      tags: List<String>.from(json['tags'] ?? const []),
      statBoosts: Map<String, int>.from(
        (json['statBoosts'] ?? const <String, dynamic>{})
            .map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
      ),
    );
  }
}

class CharacterData {
  final String? equippedUploadedOutfit;
  final List<UploadedOutfitSummary> uploadedOutfits;

  const CharacterData({
    this.equippedUploadedOutfit,
    this.uploadedOutfits = const [],
  });
}

final characterDataProvider = FutureProvider<CharacterData>((ref) async {
  try {
    final res = await ref.read(apiClientProvider).get('/character');
    final data = Map<String, dynamic>.from(res.data ?? {});
    final outfitsRaw = List<dynamic>.from(data['uploadedOutfits'] ?? const []);
    return CharacterData(
      equippedUploadedOutfit: data['equippedUploadedOutfit'] as String?,
      uploadedOutfits: outfitsRaw
          .map((e) =>
              UploadedOutfitSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList()
          .reversed
          .toList(),
    );
  } catch (e) {
    debugPrint('Character fetch error: $e');
    return const CharacterData();
  }
});

final bossEventProvider = FutureProvider<BossEvent?>((ref) async {
  final res = await ref.read(apiClientProvider).get('/leaderboard/boss');
  final data = Map<String, dynamic>.from(res.data ?? {});
  final boss = data['boss'];
  if (boss == null) return null;
  return BossEvent.fromJson(
    Map<String, dynamic>.from(boss),
    List<dynamic>.from(data['topDamageDealer'] ?? const []),
  );
});

final weeklyLeaderboardProvider =
    FutureProvider<List<LeaderboardEntry>>((ref) async {
  final res = await ref.read(apiClientProvider).get('/leaderboard/weekly');
  final list = List<dynamic>.from(res.data?['leaderboard'] ?? const []);
  return list
      .map((e) => LeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

final allTimeLeaderboardProvider =
    FutureProvider<List<LeaderboardEntry>>((ref) async {
  final res = await ref.read(apiClientProvider).get('/leaderboard/alltime');
  final list = List<dynamic>.from(res.data?['leaderboard'] ?? const []);
  return list
      .map((e) => LeaderboardEntry.fromJson(Map<String, dynamic>.from(e)))
      .toList();
});

final myRankProvider = FutureProvider<MyRankInfo>((ref) async {
  final res = await ref.read(apiClientProvider).get('/leaderboard/me/rank');
  final data = Map<String, dynamic>.from(res.data ?? {});
  final weekly = data['weeklyRank'] as Map<String, dynamic>?;
  return MyRankInfo(
    allTimeRank: (data['allTimeRank'] as num?)?.toInt() ?? 1,
    weeklyRank: (weekly?['rank'] as num?)?.toInt(),
    weeklyTotal: (weekly?['total'] as num?)?.toInt(),
  );
});

final behaviorReportProvider = FutureProvider<String>((ref) async {
  final res = await ref.read(apiClientProvider).post('/ai/behavior');
  return (res.data?['report'] as String?) ??
      'Complete a few quests to unlock your personalized AI Habit Coach report!';
});

final summonBossActionProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    await ref.read(apiClientProvider).post('/tasks/generate-boss');
    ref.invalidate(bossEventProvider);
  };
});
