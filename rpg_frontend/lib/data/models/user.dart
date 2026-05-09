class User {
  final String id;
  final String name;
  final String rpgClass;
  final int level;
  final int xp;
  final int xpToNextLevel;
  final int hp;
  final int maxHp;
  final int gold;
  final int streakDays;
  final Map<String, int> stats;

  User({
    required this.id,
    required this.name,
    required this.rpgClass,
    required this.level,
    required this.xp,
    required this.xpToNextLevel,
    required this.hp,
    required this.maxHp,
    required this.gold,
    required this.streakDays,
    required this.stats,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? json['uid'] ?? '',
      name: json['name'] ?? json['displayName'] ?? 'Adventurer',
      rpgClass: json['class'] ?? json['rpgClass'] ?? 'Adventurer',
      level: json['level'] ?? 1,
      xp: json['xp'] ?? 0,
      xpToNextLevel: json['xpToNextLevel'] ?? 100,
      hp: json['hp'] ?? 100,
      maxHp: json['maxHp'] ?? 100,
      gold: json['gold'] ?? 0,
      streakDays: json['streakDays'] ?? 0,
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
