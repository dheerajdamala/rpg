import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:rpg_frontend/core/theme/app_theme.dart';
import 'package:rpg_frontend/data/models/shop_item.dart';
import 'package:rpg_frontend/presentation/providers/arena_provider.dart';
import 'package:rpg_frontend/presentation/providers/inventory_provider.dart';
import 'package:rpg_frontend/presentation/providers/outfit_provider.dart';
import 'package:rpg_frontend/presentation/providers/user_provider.dart';
import 'package:rpg_frontend/presentation/widgets/hero_3d_viewer.dart';
import 'package:rpg_frontend/presentation/widgets/item_artwork.dart';

class CharacterScreen extends ConsumerStatefulWidget {
  const CharacterScreen({super.key});

  @override
  ConsumerState<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends ConsumerState<CharacterScreen> {
  final ImagePicker _picker = ImagePicker();

  static const _classes = ['Knight', 'Barbarian', 'Mage', 'Rogue'];

  static const List<({String label, String clip})> _animations = [
    (label: 'Idle', clip: 'Idle'),
    (label: 'Walk', clip: 'Walking_A'),
    (label: 'Run', clip: 'Running_A'),
    (label: 'Attack', clip: '1H_Melee_Attack_Slice_Diagonal'),
    (label: 'Spin', clip: '2H_Melee_Attack_Spin'),
    (label: 'Block', clip: 'Blocking'),
    (label: 'Cast', clip: 'Spellcast_Raise'),
    (label: 'Cheer', clip: 'Cheer'),
    (label: 'Jump', clip: 'Jump_Full_Short'),
    (label: 'Dodge', clip: 'Dodge_Forward'),
  ];

  static const List<({String label, Color? color})> _tints = [
    (label: 'Default', color: null),
    (label: 'Gold', color: Color(0xFFD4AF37)),
    (label: 'Emerald', color: Color(0xFF2DD4A0)),
    (label: 'Crimson', color: Color(0xFFE5484D)),
    (label: 'Sapphire', color: Color(0xFF60A5FA)),
    (label: 'Obsidian', color: Color(0xFF52525B)),
  ];

  String _activeAnim = 'Idle';
  bool _isPlaying = true;
  bool _autoRotate = true;
  Color? _armorTint;
  String _cameraOrbit = '18deg 78deg 3.6m';
  String _cameraTarget = '0m 1.0m 0m';
  int _cameraNonce = 0;

  void _setCamera(String orbit, String target) {
    setState(() {
      _cameraOrbit = orbit;
      _cameraTarget = target;
      _cameraNonce++;
    });
  }

  Set<String> _resolveActiveGearNodes(
    String heroClass,
    List<ShopItem> shopItems,
  ) {
    final active = <String>{};
    for (final item in shopItems) {
      if (item.isEquipped && item.modelPart.isNotEmpty) {
        active.add(item.modelPart);
      }
    }
    // Give each hero class clean iconic starter gear if nothing is equipped yet
    if (active.isEmpty) {
      switch (heroClass.toLowerCase()) {
        case 'barbarian':
          active.addAll({'1H_Axe', 'Barbarian_Round_Shield', 'Barbarian_Hat'});
          break;
        case 'mage':
          active.addAll({'2H_Staff', 'Spellbook', 'Mage_Hat', 'Mage_Cape'});
          break;
        case 'rogue':
          active.addAll({'Knife', 'Knife_Offhand', 'Rogue_Cape'});
          break;
        default:
          active.addAll(
              {'1H_Sword', 'Badge_Shield', 'Knight_Helmet', 'Knight_Cape'});
      }
    } else {
      // Map generic gear slots cleanly onto whichever hero class model is active
      final hasWeapon = shopItems.any((i) => i.isEquipped && i.type == 'weapon');
      final hasHead = shopItems.any((i) => i.isEquipped && i.type == 'head');
      final hasChest = shopItems.any((i) => i.isEquipped && i.type == 'chest');
      final hasShield = shopItems.any((i) => i.isEquipped && i.type == 'legs');

      final lower = heroClass.toLowerCase();
      if (lower == 'barbarian') {
        if (hasWeapon) active.add('2H_Axe');
        if (hasHead) active.add('Barbarian_Hat');
        if (hasChest) active.add('Barbarian_Cape');
        if (hasShield) active.add('Barbarian_Round_Shield');
      } else if (lower == 'mage') {
        if (hasWeapon) active.add('2H_Staff');
        if (hasHead) active.add('Mage_Hat');
        if (hasChest) active.add('Mage_Cape');
        if (hasShield) active.add('Spellbook');
      } else if (lower == 'rogue') {
        if (hasWeapon) active.addAll({'Knife', 'Knife_Offhand'});
        if (hasChest) active.add('Rogue_Cape');
        if (hasShield) active.add('1H_Crossbow');
      } else {
        // Knight: also ensure exact modelPart stays enabled
        if (hasHead) active.add('Knight_Helmet');
        if (hasChest) active.add('Knight_Cape');
      }
    }
    return active;
  }

  Future<void> _selectClass(String cls) async {
    try {
      await ref.read(userRepositoryProvider).updateProfile(rpgClass: cls);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not switch class: $e')),
      );
    }
  }

  Future<void> _showImageSourcePicker() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppTheme.border),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Scan Outfit', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                'Analyze a clothing photo with AI to earn stat bonuses.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(LucideIcons.camera, color: AppTheme.primary),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(LucideIcons.image, color: AppTheme.accent),
                title: const Text('Choose from Gallery'),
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
      // Downscale aggressively to prevent Android OOM crashes and backend >10MB errors
      image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
        requestFullMetadata: false,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Camera permission denied or unavailable.'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open image picker: $e'),
          backgroundColor: AppTheme.danger,
        ),
      );
      return;
    }

    if (image == null || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          color: AppTheme.surface,
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.primary),
                SizedBox(height: 16),
                Text('Analyzing outfit...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final result = await ref.read(outfitProvider.notifier).analyzeImage(image);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (result != null) {
        _showAnalysisResult(result);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('AI outfit analysis unavailable right now.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Analysis failed: $e'),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  void _showAnalysisResult(OutfitAnalysisResult result) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppTheme.border),
        ),
        title: Text(result.outfitType,
            style: const TextStyle(color: AppTheme.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.description,
                style: const TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 14),
            ...result.statBoosts.entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '+${e.value} ${e.key}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.accent,
                    ),
                  ),
                )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Discard',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final ok =
                  await ref.read(outfitProvider.notifier).equipResult(result);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok
                      ? 'Outfit equipped and stats applied.'
                      : 'Failed to equip outfit.'),
                ),
              );
            },
            child: const Text('Equip'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider).value;
    final heroClass =
        _classes.contains(user?.rpgClass) ? user!.rpgClass : 'Knight';
    final shopItems = ref.watch(shopProvider).value ?? const <ShopItem>[];
    final characterData = ref.watch(characterDataProvider).value;
    final activeGearNodes = _resolveActiveGearNodes(heroClass, shopItems);

    ShopItem? equippedForSlot(String slot) {
      for (final item in shopItems) {
        if (item.isEquipped && item.type == slot) return item;
      }
      return null;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hero'),
        actions: [
          IconButton(
            icon: Icon(
              _autoRotate ? LucideIcons.rotateCw : LucideIcons.pauseCircle,
              size: 20,
              color: _autoRotate ? AppTheme.primary : AppTheme.textSecondary,
            ),
            tooltip: 'Toggle Auto-Rotate',
            onPressed: () => setState(() => _autoRotate = !_autoRotate),
          ),
          IconButton(
            icon: const Icon(LucideIcons.camera, size: 20),
            tooltip: 'Scan Outfit',
            onPressed: _showImageSourcePicker,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── 3D Hero Stage ─────────────────────────────────────────────────
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Color(0xFF0E0E13),
                border: Border(bottom: BorderSide(color: AppTheme.border)),
              ),
              child: Stack(
                children: [
                  Hero3DViewer(
                    heroClass: heroClass,
                    activeGearNodes: activeGearNodes,
                    armorTint: _armorTint,
                    animationName: _activeAnim,
                    isPlaying: _isPlaying,
                    autoRotate: _autoRotate,
                    cameraOrbit: _cameraOrbit,
                    cameraTarget: _cameraTarget,
                    cameraNonce: _cameraNonce,
                  ),
                  // Top class switcher pills
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _classes.map((cls) {
                          final active = heroClass == cls;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(cls,
                                  style: const TextStyle(fontSize: 11)),
                              selected: active,
                              onSelected: (_) => _selectClass(cls),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  // Camera controls
                  Positioned(
                    bottom: 54,
                    right: 12,
                    child: Column(
                      children: [
                        _MiniIconBtn(
                          icon: _isPlaying
                              ? LucideIcons.pause
                              : LucideIcons.play,
                          tooltip: _isPlaying ? 'Pause' : 'Play',
                          onTap: () =>
                              setState(() => _isPlaying = !_isPlaying),
                        ),
                        const SizedBox(height: 6),
                        _MiniIconBtn(
                          icon: LucideIcons.user,
                          tooltip: 'Portrait',
                          onTap: () =>
                              _setCamera('14deg 80deg 1.85m', '0m 1.35m 0m'),
                        ),
                        const SizedBox(height: 6),
                        _MiniIconBtn(
                          icon: LucideIcons.rotateCcw,
                          tooltip: 'Full Body',
                          onTap: () =>
                              _setCamera('18deg 78deg 3.6m', '0m 1.0m 0m'),
                        ),
                      ],
                    ),
                  ),
                  // Animation strip
                  Positioned(
                    bottom: 10,
                    left: 12,
                    right: 12,
                    child: SizedBox(
                      height: 32,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _animations.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) {
                          final anim = _animations[i];
                          final active = _activeAnim == anim.clip;
                          return ChoiceChip(
                            label: Text(anim.label,
                                style: const TextStyle(fontSize: 11)),
                            selected: active,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() {
                              _activeAnim = anim.clip;
                              _isPlaying = true;
                            }),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Customization & Equipped Gear Panel ───────────────────────────
          Expanded(
            flex: 4,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                // Armor Tint row
                Row(
                  children: [
                    const Text(
                      'TINT',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 28,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _tints.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final t = _tints[i];
                            final active = _armorTint == t.color;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () =>
                                  setState(() => _armorTint = t.color),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: t.color ?? AppTheme.surfaceVariant,
                                  border: Border.all(
                                    color: active
                                        ? AppTheme.primary
                                        : AppTheme.border,
                                    width: active ? 2.4 : 1,
                                  ),
                                ),
                                child: t.color == null
                                    ? const Icon(LucideIcons.x,
                                        size: 12,
                                        color: AppTheme.textSecondary)
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _showImageSourcePicker,
                      icon: const Icon(LucideIcons.shirt, size: 15),
                      label: const Text('Scan'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'EQUIPPED GEAR',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                        child: _EquipSlot('Head', LucideIcons.hardHat,
                            equippedForSlot('head'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _EquipSlot('Chest', LucideIcons.shirt,
                            equippedForSlot('chest'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _EquipSlot('Shield', LucideIcons.shield,
                            equippedForSlot('legs'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _EquipSlot('Weapon', LucideIcons.sword,
                            equippedForSlot('weapon'))),
                  ],
                ),
                if (characterData != null &&
                    characterData.uploadedOutfits.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'SCANNED OUTFITS',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: characterData.uploadedOutfits.map((outfit) {
                      final active =
                          outfit.id == characterData.equippedUploadedOutfit;
                      return ActionChip(
                        label: Text(outfit.name,
                            style: const TextStyle(fontSize: 11)),
                        backgroundColor: active
                            ? AppTheme.primary.withValues(alpha: 0.22)
                            : AppTheme.surface,
                        onPressed: active
                            ? null
                            : () async {
                                await ref
                                    .read(outfitRepositoryProvider)
                                    .equipUploadedOutfit(outfit.id);
                              },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MiniIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface.withValues(alpha: 0.9),
      shape: const CircleBorder(side: BorderSide(color: AppTheme.border)),
      child: IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 16, color: AppTheme.textPrimary),
        onPressed: onTap,
      ),
    );
  }
}

class _EquipSlot extends StatelessWidget {
  final String label;
  final IconData icon;
  final ShopItem? item;

  const _EquipSlot(this.label, this.icon, this.item);

  @override
  Widget build(BuildContext context) {
    final hasItem = item != null;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasItem ? AppTheme.primary : AppTheme.border,
                width: hasItem ? 1.5 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: hasItem
                  ? ItemArtwork(
                      itemId: item!.id,
                      fallbackIcon: icon,
                      accentColor: AppTheme.primary,
                    )
                  : Icon(icon, color: AppTheme.textMuted, size: 22),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hasItem ? item!.name : label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: hasItem ? AppTheme.primary : AppTheme.textMuted,
          ),
        ),
      ],
    );
  }
}
