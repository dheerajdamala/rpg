import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/services/api_client.dart';

class OutfitAnalysisResult {
  final String outfitId;
  final String outfitType;
  final String description;
  final Map<String, int> statBoosts;

  OutfitAnalysisResult({
    required this.outfitId,
    required this.outfitType,
    required this.description,
    required this.statBoosts,
  });

  factory OutfitAnalysisResult.fromJson(Map<String, dynamic> json) {
    final data = Map<String, dynamic>.from(json['outfit'] ?? json);
    final tags = List<String>.from(data['tags'] ?? []);
    return OutfitAnalysisResult(
      outfitId: data['id'] ?? data['outfitId'] ?? '',
      outfitType: data['outfit_type'] ??
          (tags.isNotEmpty ? tags.first : 'Uploaded Outfit'),
      description: data['aiDescription'] ?? data['description'] ?? '',
      statBoosts: Map<String, int>.from(
          data['statBoosts'] ?? data['stat_boosts'] ?? {}),
    );
  }
}

class OutfitRepository {
  final Ref ref;
  OutfitRepository(this.ref);

  Future<OutfitAnalysisResult> analyzeOutfit(XFile imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final imageBase64 = base64Encode(bytes);

      final response = await ref.read(apiClientProvider).post(
        '/character/upload-outfit',
        data: {
          'imageBase64': imageBase64,
          'imageName': imageFile.name.isNotEmpty
              ? imageFile.name
              : 'Camera Outfit',
        },
      );

      final code = response.statusCode ?? 0;
      if (code >= 200 && code < 300) {
        return OutfitAnalysisResult.fromJson(
            Map<String, dynamic>.from(response.data));
      } else {
        throw Exception('Failed to analyze outfit: $code');
      }
    } catch (e) {
      debugPrint('AI Service Error: $e');
      rethrow;
    }
  }

  Future<void> equipUploadedOutfit(String outfitId) async {
    await ref.read(apiClientProvider).patch(
      '/character/equip-uploaded-outfit',
      data: {'outfitId': outfitId},
    );
    ref.invalidate(userProvider);
    ref.invalidate(characterDataProvider);
  }
}

final outfitRepositoryProvider = Provider<OutfitRepository>((ref) {
  return OutfitRepository(ref);
});

class OutfitNotifier extends StateNotifier<AsyncValue<OutfitAnalysisResult?>> {
  final OutfitRepository _repository;

  OutfitNotifier(this._repository) : super(const AsyncData(null));

  Future<OutfitAnalysisResult?> analyzeImage(XFile imageFile) async {
    state = const AsyncLoading();
    try {
      final result = await _repository.analyzeOutfit(imageFile);
      state = AsyncData(result);
      _repository.ref.invalidate(characterDataProvider);
      return result;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<bool> equipResult(OutfitAnalysisResult result) async {
    try {
      await _repository.equipUploadedOutfit(result.outfitId);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  void clearResult() {
    state = const AsyncData(null);
  }
}

final outfitProvider =
    StateNotifierProvider<OutfitNotifier, AsyncValue<OutfitAnalysisResult?>>(
        (ref) {
  return OutfitNotifier(ref.watch(outfitRepositoryProvider));
});
