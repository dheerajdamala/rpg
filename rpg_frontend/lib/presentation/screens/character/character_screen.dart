import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_3d_controller/flutter_3d_controller.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/data/models/shop_item.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/inventory_provider.dart';
import 'package:rpg_frontend/presentation/providers/outfit_provider.dart';
import 'package:rpg_frontend/presentation/widgets/item_artwork.dart';

class CharacterScreen extends ConsumerStatefulWidget {
  const CharacterScreen({super.key});

  @override
  ConsumerState<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends ConsumerState<CharacterScreen> {
  final Flutter3DController _controller = Flutter3DController();
  final ImagePicker _picker = ImagePicker();

  static const String _avatarUrl = 'assets/models/avatar.glb';

  static const List<({String label, String clip})> _presetAnimations = [
    (label: 'Idle', clip: 'Rig|idle'),
    (label: 'Walk', clip: 'Rig|walk'),
    (label: 'Run', clip: 'Rig|run'),
    (label: 'Jump', clip: 'Rig|jump'),
    (label: 'Talk', clip: 'Rig|cycle_talking'),
    (label: 'Pose', clip: 'Rig|Static_Pose'),
  ];

  String _activeAnimation = 'Rig|idle';
  bool _isPlaying = true;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    // Kick off the idle animation once the embedded model-viewer finishes loading.
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted || _initialized) return;
      _initialized = true;
      _playAnimation('Rig|idle');
    });
  }

  void _playAnimation(String clip) {
    setState(() {
      _activeAnimation = clip;
      _isPlaying = true;
    });
    _controller.playAnimation(animationName: clip);
  }

  void _togglePlayback() {
    setState(() => _isPlaying = !_isPlaying);
    if (_isPlaying) {
      _controller.playAnimation(animationName: _activeAnimation);
    } else {
      _controller.pauseAnimation();
    }
  }

  void _focusFullBody() {
    _controller.resetCameraTarget();
    _controller.resetCameraOrbit();
  }

  void _focusPortrait() {
    _controller.setCameraTarget(0, 1.45, 0);
    _controller.setCameraOrbit(12, 82, 1.6);
  }

  void _focusHeroAngle() {
    _controller.setCameraTarget(0, 0.95, 0);
    _controller.setCameraOrbit(-28, 78, 3.0);
  }

  Future<void> _showImageSourcePicker() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AI Outfit Vision',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Scan a real outfit to analyze style and boost hero stats.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(LucideIcons.camera, color: AppTheme.accent),
                title: const Text('Take Photo'),
                subtitle: const Text('Use camera to capture your outfit'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading:
                    const Icon(LucideIcons.image, color: AppTheme.secondary),
                title: const Text('Choose from Gallery'),
                subtitle: const Text('Select an existing photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null && mounted) {
      await _pickImageAndAnalyze(source);
    }
  }

  Future<void> _pickImageAndAnalyze(ImageSource source) async {
    XFile? image;
    try {
      image = await _picker.pickImage(source: source, imageQuality: 85);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open picker: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
      return;
    }

    if (image == null || !mounted) return;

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
      final result = await ref.read(outfitProvider.notifier).analyzeImage(image);
      if (!mounted) return;
      Navigator.pop(context);

      if (result != null) {
        _showAnalysisResult(result);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to analyze outfit.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Outfit analysis failed: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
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
    final shopItems = ref.watch(shopProvider).value ?? const <ShopItem>[];
    final characterData = ref.watch(characterDataProvider).value;
    ShopItem? equippedForSlot(String slot) {
      for (final item in shopItems) {
        if (item.isEquipped && item.type == slot) return item;
      }
      return null;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hero Avatar'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.camera),
            tooltip: 'AI Outfit Vision',
            onPressed: _showImageSourcePicker,
          ),
        ],
      ),
      body: Column(
        children: [
          // 3D Avatar Studio Viewer Area
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.15),
                  radius: 1.05,
                  colors: [
                    Color(0xFF28332B),
                    Color(0xFF141A16),
                    AppTheme.background,
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Flutter3DViewer(
                    controller: _controller,
                    src: _avatarUrl,
                    progressBarColor: AppTheme.secondary,
                  ),
                  // Subtle studio badge
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.surface.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: AppTheme.secondary.withValues(alpha: 0.35)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome,
                              size: 13, color: AppTheme.secondary),
                          SizedBox(width: 6),
                          Text(
                            'PBR Studio',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Camera Controls Overlay
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: Column(
                      children: [
                        _buildControlButton(
                          _isPlaying ? LucideIcons.pause : LucideIcons.play,
                          _isPlaying ? 'Pause' : 'Play',
                          _togglePlayback,
                        ),
                        const SizedBox(height: 8),
                        _buildControlButton(
                          LucideIcons.user,
                          'Portrait',
                          _focusPortrait,
                        ),
                        const SizedBox(height: 8),
                        _buildControlButton(
                          LucideIcons.compass,
                          'Hero Angle',
                          _focusHeroAngle,
                        ),
                        const SizedBox(height: 8),
                        _buildControlButton(
                          LucideIcons.rotateCcw,
                          'Reset View',
                          _focusFullBody,
                        ),
                      ],
                    ),
                  ),
                  // Animation Selector Bar
                  Positioned(
                    bottom: 12,
                    left: 12,
                    right: 68,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _presetAnimations.map((anim) {
                          final active = _activeAnimation == anim.clip;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                anim.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: active
                                      ? Colors.black
                                      : AppTheme.textPrimary,
                                ),
                              ),
                              selected: active,
                              selectedColor: AppTheme.secondary,
                              backgroundColor:
                                  AppTheme.surface.withValues(alpha: 0.85),
                              side: BorderSide(
                                color: active
                                    ? AppTheme.secondary
                                    : AppTheme.primary.withValues(alpha: 0.3),
                              ),
                              onSelected: (_) => _playAnimation(anim.clip),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Equipment Panel
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Equipped Gear',
                          style: Theme.of(context).textTheme.titleLarge),
                      TextButton.icon(
                        onPressed: _showImageSourcePicker,
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.accent,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                        ),
                        icon: const Icon(LucideIcons.shirt, size: 16),
                        label: const Text(
                          'Scan Outfit',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 4,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      children: [
                        _buildEquipSlot('Head', LucideIcons.hardHat,
                            equippedForSlot('head')),
                        _buildEquipSlot('Chest', LucideIcons.shirt,
                            equippedForSlot('chest')),
                        _buildEquipSlot('Feet', LucideIcons.triangle,
                            equippedForSlot('feet')),
                        _buildEquipSlot('Weapon', LucideIcons.sword,
                            equippedForSlot('weapon')),
                      ],
                    ),
                  ),
                  if (characterData != null &&
                      characterData.uploadedOutfits.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Scanned Outfits',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: characterData.uploadedOutfits.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (ctx, i) {
                          final outfit = characterData.uploadedOutfits[i];
                          final isEquipped = outfit.id ==
                              characterData.equippedUploadedOutfit;
                          return ActionChip(
                            label: Text(
                              outfit.name,
                              style: TextStyle(
                                fontSize: 11,
                                color: isEquipped
                                    ? Colors.black
                                    : AppTheme.textPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            backgroundColor: isEquipped
                                ? AppTheme.accent
                                : AppTheme.surfaceVariant,
                            onPressed: isEquipped
                                ? null
                                : () async {
                                    await ref
                                        .read(outfitRepositoryProvider)
                                        .equipUploadedOutfit(outfit.id);
                                    if (!ctx.mounted) return;
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content:
                                            Text('${outfit.name} equipped!'),
                                        backgroundColor: AppTheme.accent,
                                      ),
                                    );
                                  },
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton(
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: 0.85),
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.secondary.withValues(alpha: 0.25)),
      ),
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
        padding: EdgeInsets.zero,
        icon: Icon(icon, color: AppTheme.textPrimary, size: 18),
        onPressed: onPressed,
      ),
    );
  }

  Widget _buildEquipSlot(String label, IconData icon, ShopItem? item) {
    final hasItem = item != null;
    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0D100C),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: hasItem
                    ? AppTheme.accent
                    : AppTheme.primary.withValues(alpha: 0.3),
                width: hasItem ? 1.8 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: hasItem
                  ? ItemArtwork(
                      itemId: item.id,
                      fallbackUrl: item.iconUrl,
                      fallbackIcon: icon,
                      accentColor: AppTheme.accent,
                    )
                  : Center(
                      child: Icon(
                        icon,
                        color: AppTheme.textSecondary,
                        size: 26,
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hasItem ? item.name : label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            color: hasItem ? AppTheme.accent : AppTheme.textSecondary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
