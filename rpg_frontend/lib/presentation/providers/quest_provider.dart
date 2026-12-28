import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/services/api_client.dart';
import 'package:rpg_frontend/services/cache_store.dart';

class QuestCompletionResult {
  final bool success;
  final int xpEarned;
  final int goldEarned;
  final bool leveledUp;
  final int newLevel;
  final int newStreak;
  final int bossDamage;
  final bool bossDefeated;
  final String? bossName;
  final List<String> newRewards;

  const QuestCompletionResult({
    required this.success,
    this.xpEarned = 0,
    this.goldEarned = 0,
    this.leveledUp = false,
    this.newLevel = 1,
    this.newStreak = 0,
    this.bossDamage = 0,
    this.bossDefeated = false,
    this.bossName,
    this.newRewards = const [],
  });
}

class QuestRepository {
  final Ref ref;
  QuestRepository(this.ref);

  Future<List<QuestTask>> fetchTasks() async {
    try {
      final dio = ref.read(apiClientProvider);
      final response = await dio.get('/tasks');
      if (response.data != null) {
        final List data = response.data['tasks'] ?? [];
        await CacheStore.writeJson('tasks', data);
        return data.map((json) => QuestTask.fromJson(json)).toList();
      }
      return [];
    } catch (e) {
      debugPrint('Failed to fetch tasks: $e');
      final cached = await CacheStore.readJson<List<dynamic>>('tasks');
      if (cached != null) {
        return cached
            .map((json) => QuestTask.fromJson(Map<String, dynamic>.from(json)))
            .toList();
      }
      rethrow;
    }
  }

  Future<void> createTask({
    required String title,
    required String description,
    required String category,
    required String difficulty,
    required DateTime dueDate,
  }) async {
    final dio = ref.read(apiClientProvider);
    await dio.post('/tasks', data: {
      'title': title,
      'description': description,
      'category': category,
      'difficulty': difficulty,
      'dueDate': dueDate.toIso8601String(),
    });
  }

  Future<List<QuestTask>> fetchSuggestions() async {
    final dio = ref.read(apiClientProvider);
    final response = await dio.post('/ai/suggest');
    final List data = response.data['suggestions'] ?? [];
    return data
        .map((json) => QuestTask.fromJson({
              ...Map<String, dynamic>.from(json),
              'id': json['title'] ?? '',
              'dueDate':
                  DateTime.now().add(const Duration(days: 1)).toIso8601String(),
            }))
        .toList();
  }

  Future<QuestCompletionResult> completeTask(String id) async {
    try {
      final dio = ref.read(apiClientProvider);
      final res = await dio.patch('/tasks/$id/complete');
      final data = Map<String, dynamic>.from(res.data ?? {});
      ref.invalidate(userProvider);
      ref.invalidate(bossEventProvider);
      ref.invalidate(weeklyLeaderboardProvider);
      ref.invalidate(myRankProvider);
      return QuestCompletionResult(
        success: true,
        xpEarned: (data['xpEarned'] as num?)?.toInt() ?? 0,
        goldEarned: (data['goldEarned'] as num?)?.toInt() ?? 0,
        leveledUp: data['leveledUp'] == true,
        newLevel: (data['newLevel'] as num?)?.toInt() ?? 1,
        newStreak: (data['newStreak'] as num?)?.toInt() ?? 0,
        bossDamage: (data['bossDamage'] as num?)?.toInt() ?? 0,
        bossDefeated: data['bossDefeated'] == true,
        bossName: data['bossName'] as String?,
        newRewards: List<String>.from(data['newRewards'] ?? const []),
      );
    } catch (e) {
      debugPrint('Failed to complete task: $e');
      return const QuestCompletionResult(success: false);
    }
  }

  Future<bool> failTask(String id) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.patch('/tasks/$id/fail');
      ref.invalidate(userProvider);
      return true;
    } catch (e) {
      debugPrint('Failed to fail task: $e');
      return false;
    }
  }

  Future<bool> deleteTask(String id) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.delete('/tasks/$id');
      return true;
    } catch (e) {
      debugPrint('Failed to delete task: $e');
      return false;
    }
  }
}

final questRepositoryProvider = Provider<QuestRepository>((ref) {
  return QuestRepository(ref);
});

class QuestNotifier extends StateNotifier<AsyncValue<List<QuestTask>>> {
  final QuestRepository _repository;

  QuestNotifier(this._repository) : super(const AsyncLoading()) {
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await _repository.fetchTasks();
      state = AsyncData(
        tasks.where((t) => !t.isCompleted && !t.isFailed).toList(),
      );
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> refresh() => _loadTasks();

  Future<QuestCompletionResult> completeQuest(String id) async {
    final previous = state.value;
    if (previous != null) {
      state = AsyncData(
        previous
            .map((q) => q.id == id ? q.copyWith(isCompleted: true) : q)
            .toList(),
      );
    }

    final result = await _repository.completeTask(id);
    if (result.success) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && state.value != null) {
          state = AsyncData(state.value!.where((q) => q.id != id).toList());
        }
      });
    } else if (previous != null && mounted) {
      state = AsyncData(previous);
    }
    return result;
  }

  Future<bool> failQuest(String id) async {
    final previous = state.value;
    if (previous != null) {
      state = AsyncData(
        previous
            .map((q) => q.id == id ? q.copyWith(isFailed: true) : q)
            .toList(),
      );
    }

    final ok = await _repository.failTask(id);
    if (ok) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && state.value != null) {
          state = AsyncData(state.value!.where((q) => q.id != id).toList());
        }
      });
    } else if (previous != null && mounted) {
      state = AsyncData(previous);
    }
    return ok;
  }

  Future<bool> deleteQuest(String id) async {
    final previous = state.value;
    if (previous != null) {
      state = AsyncData(previous.where((q) => q.id != id).toList());
    }
    final ok = await _repository.deleteTask(id);
    if (!ok && previous != null && mounted) {
      state = AsyncData(previous);
    }
    return ok;
  }

  Future<void> createQuest({
    required String title,
    required String description,
    required String category,
    required String difficulty,
    DateTime? dueDate,
  }) async {
    await _repository.createTask(
      title: title,
      description: description,
      category: category,
      difficulty: difficulty,
      dueDate: dueDate ?? DateTime.now().add(const Duration(days: 1)),
    );
    await _loadTasks();
  }

  Future<List<QuestTask>> suggestions() {
    return _repository.fetchSuggestions();
  }
}

final questsProvider =
    StateNotifierProvider<QuestNotifier, AsyncValue<List<QuestTask>>>((ref) {
  return QuestNotifier(ref.watch(questRepositoryProvider));
});
