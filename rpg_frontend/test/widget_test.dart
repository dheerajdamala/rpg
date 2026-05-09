import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';

void main() {
  test('QuestTask parses backend completion flags', () {
    final quest = QuestTask.fromJson({
      'id': 'q1',
      'title': 'Test Quest',
      'completed': true,
      'failed': false,
    });

    expect(quest.isCompleted, isTrue);
    expect(quest.isFailed, isFalse);
  });
}
