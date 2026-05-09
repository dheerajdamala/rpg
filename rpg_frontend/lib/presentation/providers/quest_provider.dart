import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpg_frontend/data/models/quest_task.dart';
import 'package:rpg_frontend/services/api_client.dart';
import 'package:rpg_frontend/services/cache_store.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';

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

  Future<void> completeTask(String id) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.patch('/tasks/$id/complete');
      // Refresh user profile to get new XP/Gold
      ref.invalidate(userProvider);
    } catch (e) {
      debugPrint('Failed to complete task: $e');
    }
  }

  Future<void> failTask(String id) async {
    try {
      final dio = ref.read(apiClientProvider);
      await dio.patch('/tasks/$id/fail');
      // Refresh user profile to get new HP
      ref.invalidate(userProvider);
    } catch (e) {
      debugPrint('Failed to fail task: $e');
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
      // Only show pending tasks
      state = AsyncData(
        tasks.where((t) => !t.isCompleted && !t.isFailed).toList(),
      );
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> completeQuest(String id) async {
    // Optimistic UI update
    if (state.value != null) {
      final currentTasks = state.value!;
      state = AsyncData(
        currentTasks
            .map((q) => q.id == id ? q.copyWith(isCompleted: true) : q)
            .toList(),
      );

      // Remove from view shortly after
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted && state.value != null) {
          state = AsyncData(state.value!.where((q) => q.id != id).toList());
        }
      });
    }

    // Hit Backend
    await _repository.completeTask(id);
  }

  Future<void> failQuest(String id) async {
    // Optimistic UI update
    if (state.value != null) {
      final currentTasks = state.value!;
      state = AsyncData(
        currentTasks
            .map((q) => q.id == id ? q.copyWith(isFailed: true) : q)
            .toList(),
      );

      // Remove from view shortly after
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted && state.value != null) {
          state = AsyncData(state.value!.where((q) => q.id != id).toList());
        }
      });
    }

    // Hit Backend
    await _repository.failTask(id);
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
