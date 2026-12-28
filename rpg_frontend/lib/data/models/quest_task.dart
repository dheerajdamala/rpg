class QuestTask {
  final String id;
  final String title;
  final String description;
  final String category; // fitness, study, social, creative, chore
  final String difficulty; // easy, medium, hard, epic
  final int xpReward;
  final int goldReward;
  final int hpPenalty;
  final DateTime dueDate;
  final bool isCompleted;
  final bool isFailed;

  QuestTask({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.difficulty,
    required this.xpReward,
    this.goldReward = 0,
    required this.hpPenalty,
    required this.dueDate,
    this.isCompleted = false,
    this.isFailed = false,
  });

  QuestTask copyWith({
    bool? isCompleted,
    bool? isFailed,
  }) {
    return QuestTask(
      id: id,
      title: title,
      description: description,
      category: category,
      difficulty: difficulty,
      xpReward: xpReward,
      goldReward: goldReward,
      hpPenalty: hpPenalty,
      dueDate: dueDate,
      isCompleted: isCompleted ?? this.isCompleted,
      isFailed: isFailed ?? this.isFailed,
    );
  }

  factory QuestTask.fromJson(Map<String, dynamic> json) {
    return QuestTask(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? 'general',
      difficulty: json['difficulty'] ?? 'easy',
      xpReward: (json['xpReward'] as num?)?.toInt() ?? 0,
      goldReward: (json['goldReward'] as num?)?.toInt() ?? 0,
      hpPenalty: (json['hpPenalty'] as num?)?.toInt() ?? 0,
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'])
          : DateTime.now(),
      isCompleted: json['completed'] ?? (json['status'] == 'completed'),
      isFailed: json['failed'] ?? (json['status'] == 'failed'),
    );
  }
}
