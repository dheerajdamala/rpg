class User {
  final String id;
  final String name;
  final String rpgClass;
  final String title;
  final String avatarUrl;
  final int level;
  final int xp;
  final int totalXp;
  final int xpToNextLevel;
  final int hp;
  final int maxHp;
  final int gold;
  final int weeklyXp;
  final int streakDays;
  final int longestStreak;
  final List<String> achievements;
  final Map<String, int> stats;

  User({
    required this.id,
    required this.name,
    required this.rpgClass,
    this.title = 'Adventurer',
    this.avatarUrl = '',
    required this.level,
    required this.xp,
    this.totalXp = 0,
    required this.xpToNextLevel,
    required this.hp,
    required this.maxHp,
    required this.gold,
    this.weeklyXp = 0,
    required this.streakDays,
    this.longestStreak = 0,
    this.achievements = const [],
    required this.stats,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    final rawAchievements = json['achievements'];
    final achievements = rawAchievements is List
        ? rawAchievements.map((e) => e.toString()).toList()
        : const <String>[];

    return User(
      id: json['id'] ?? json['uid'] ?? '',
      name: json['name'] ?? json['displayName'] ?? 'Adventurer',
      rpgClass: json['class'] ?? json['rpgClass'] ?? 'Adventurer',
      title: json['title'] ?? json['class'] ?? 'Adventurer',
      avatarUrl: (json['avatarUrl'] as String?) ?? '',
      level: (json['level'] as num?)?.toInt() ?? 1,
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      totalXp: (json['totalXp'] as num?)?.toInt() ?? 0,
      xpToNextLevel: (json['xpToNextLevel'] as num?)?.toInt() ?? 500,
      hp: (json['hp'] as num?)?.toInt() ?? 100,
      maxHp: (json['maxHp'] as num?)?.toInt() ?? 100,
      gold: (json['gold'] as num?)?.toInt() ?? 0,
      weeklyXp: (json['weeklyXp'] as num?)?.toInt() ?? 0,
      streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
      longestStreak: (json['longestStreak'] as num?)?.toInt() ?? 0,
      achievements: achievements,
      stats: _parseStats(json['stats']),
    );
  }

  static Map<String, int> _parseStats(dynamic value) {
    final raw = Map<String, dynamic>.from(value ?? {});
    return {
      'STR': raw['STR'] ?? raw['strength'] ?? 0,
      'INT': raw['INT'] ?? raw['intelligence'] ?? 0,
      'DIS': raw['DIS'] ?? raw['discipline'] ?? 0,
      'CRE': raw['CRE'] ?? raw['creativity'] ?? 0,
      'SOC': raw['SOC'] ?? raw['social'] ?? 0,
    }.map((key, value) => MapEntry(key, (value as num).toInt()));
  }
}
