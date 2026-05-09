import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_3d_controller/flutter_3d_controller.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/presentation/providers/outfit_provider.dart';
import 'package:lucide_icons/lucide_icons.dart';

class CharacterScreen extends ConsumerStatefulWidget {
  const CharacterScreen({super.key});

  @override
  ConsumerState<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends ConsumerState<CharacterScreen> {
  final Flutter3DController _controller = Flutter3DController();
  final ImagePicker _picker = ImagePicker();

  final String avatarUrl = 'assets/models/avatar.glb';

  Future<void> _pickImageAndAnalyze() async {
    // Show loading overlay
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          color: AppTheme.surfaceVariant,
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.primary),
                SizedBox(height: 16),
                Text('AI Analyzing Outfit...',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.camera);

      if (image == null) {
        if (mounted) Navigator.pop(context); // Close loading
        return;
      }

      final result =
          await ref.read(outfitProvider.notifier).analyzeImage(image.path);

      if (mounted) {
        Navigator.pop(context); // Close loading

        if (result != null) {
          _showAnalysisResult(result);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Failed to analyze outfit.'),
                backgroundColor: AppTheme.danger),
          );
        }
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      debugPrint('Error picking image: $e');
    }
  }

  void _showAnalysisResult(OutfitAnalysisResult result) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceVariant,
        title: Text(
          'New Equipment: ${result.outfitType}',
          style: const TextStyle(color: AppTheme.primary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.description,
                style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 16),
            const Text('Stat Boosts:',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...result.statBoosts.entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.arrowUpCircle,
                          color: AppTheme.accent, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        '+${e.value} ${e.key}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accent,
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Discard',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: () async {
              Navigator.pop(context);
              final success =
                  await ref.read(outfitProvider.notifier).equipResult(result);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(success
                      ? 'Outfit equipped. Stats applied.'
                      : 'Failed to equip outfit.'),
                  backgroundColor: success ? AppTheme.accent : AppTheme.danger,
                ),
              );
            },
            child: const Text('Equip Outfit',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Character Customization'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.camera),
            tooltip: 'AI Outfit Vision',
            onPressed: _pickImageAndAnalyze,
          ),
        ],
      ),
      body: Column(
        children: [
          // 3D Avatar Viewer Area
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  colors: [AppTheme.surfaceVariant, AppTheme.background],
                  radius: 1.0,
                ),
              ),
              child: Stack(
                children: [
                  Flutter3DViewer(
                    controller: _controller,
                    src: avatarUrl,
                    progressBarColor: AppTheme.primary,
                  ),
                  // Controls Overlay
                  Positioned(
                    bottom: 16,
                    right: 16,
                    child: Column(
                      children: [
                        _buildControlButton(LucideIcons.rotateCcw,
                            () => _controller.resetCameraTarget()),
                        const SizedBox(height: 8),
                        _buildControlButton(LucideIcons.zoomIn,
                            () => _controller.setCameraOrbit(20, 20, 5)),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),

          // Equipment Grid
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 12,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Equipped Items',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 4,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      children: [
                        _buildEquipSlot('Head', LucideIcons.hardHat),
                        _buildEquipSlot('Chest', LucideIcons.shirt),
                        _buildEquipSlot('Legs', LucideIcons.triangle),
                        _buildEquipSlot('Weapon', LucideIcons.sword),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _pickImageAndAnalyze,
        backgroundColor: AppTheme.accent,
        icon: const Icon(LucideIcons.shirt, color: Colors.black),
        label: const Text('Change Outfit',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildControlButton(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.8),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildEquipSlot(String label, IconData icon) {
    return Column(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
            ),
            child: Center(
              child: Icon(icon, color: AppTheme.textSecondary, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(
                fontSize: 10,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}
