class ShopItem {
  final String id;
  final String name;
  final String description;
  final String type; // head, chest, legs, feet, weapon
  final String rarity; // common, uncommon, rare, epic, legendary
  final String modelPart; // KayKit GLB mesh node name to toggle when equipped
  final int cost;
  final int requiredLevel;
  final Map<String, int> statBoosts;
  final bool isOwned;
  final bool isEquipped;
  final String iconUrl;

  ShopItem({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    this.rarity = 'common',
    this.modelPart = '',
    required this.cost,
    required this.requiredLevel,
    required this.statBoosts,
    this.isOwned = false,
    this.isEquipped = false,
    this.iconUrl = '',
  });

  factory ShopItem.fromJson(Map<String, dynamic> json) {
    return ShopItem(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      type: json['slot'] ?? json['type'] ?? 'misc',
      rarity: json['rarity'] ?? 'common',
      modelPart: (json['modelPart'] as String?) ?? '',
      cost: json['cost'] ?? json['price'] ?? 0,
      requiredLevel: json['requiredLevel'] ?? json['unlockLevel'] ?? 1,
      statBoosts: _parseStats(json['statBoosts'] ?? json['statsBonus']),
      isOwned: json['isOwned'] ?? json['owned'] ?? false,
      isEquipped: json['isEquipped'] ?? false,
      iconUrl: json['iconUrl'] ?? '',
    );
  }

  static Map<String, int> _parseStats(dynamic value) {
    final raw = Map<String, dynamic>.from(value ?? {});
    return raw.map((key, value) {
      final normalized = {
            'strength': 'STR',
            'intelligence': 'INT',
            'discipline': 'DIS',
            'creativity': 'CRE',
            'social': 'SOC',
          }[key] ??
          key.toUpperCase();
      return MapEntry(normalized, (value as num).toInt());
    });
  }

  ShopItem copyWith({bool? isOwned, bool? isEquipped}) {
    return ShopItem(
      id: id,
      name: name,
      description: description,
      type: type,
      rarity: rarity,
      modelPart: modelPart,
      cost: cost,
      requiredLevel: requiredLevel,
      statBoosts: statBoosts,
      isOwned: isOwned ?? this.isOwned,
      isEquipped: isEquipped ?? this.isEquipped,
      iconUrl: iconUrl,
    );
  }
}
