import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../core/controllers/custom_card_controller.dart';
import '../../core/models/custom_card_models.dart';
import '../../core/models/role.dart';
import '../../core/services/custom_card_image_processor.dart';
import '../../core/services/photo_picker_service.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';
import 'photo_crop_editor_screen.dart';

/// Management hub for Custom Photo Cards: mode switching (Default / Custom / Mixed),
/// role-count filtering, original vs custom preview, gallery/camera selection, and reset.
class CustomCardsScreen extends StatefulWidget {
  const CustomCardsScreen({
    super.key,
    this.photoPickerService,
  });

  final PhotoPickerService? photoPickerService;

  @override
  State<CustomCardsScreen> createState() => _CustomCardsScreenState();
}

class _CustomCardsScreenState extends State<CustomCardsScreen> {
  int? _filterPlayerCount;
  bool _busy = false;

  PhotoPickerService get _picker =>
      widget.photoPickerService ?? ImagePickerPhotoService();

  List<RoleType> get _visibleRoles {
    if (_filterPlayerCount == null) {
      return GameConstants.rolesByPlayerCount[GameConstants.maxPlayers]!;
    }
    return GameConstants.rolesByPlayerCount[_filterPlayerCount] ??
        GameConstants.rolesByPlayerCount[GameConstants.maxPlayers]!;
  }

  Future<void> _pickAndEditPhoto(
    BuildContext context,
    RoleType role,
    PhotoSelectionSource source,
  ) async {
    if (_busy) return;
    final customCards = CustomCardScope.of(context);
    final game = GameScope.of(context);
    game.playUiClick();

    setState(() => _busy = true);
    try {
      final pickResult = await _picker.pickPhoto(source);
      if (!context.mounted) return;

      if (pickResult.status == PhotoPickStatus.cancelled) {
        return;
      }
      if (pickResult.status == PhotoPickStatus.permissionDenied ||
          pickResult.status == PhotoPickStatus.error ||
          pickResult.bytes == null) {
        await _showFriendlyAlert(
          context,
          title: pickResult.status == PhotoPickStatus.permissionDenied
              ? 'Permission Required'
              : 'Photo Unavailable',
          message: pickResult.errorMessage ??
              'Unable to load the selected image. Please try another photo.',
        );
        return;
      }

      // Pre-validate image format, dimensions, and size before opening editor.
      await CustomCardImageProcessor.validateImageBytes(pickResult.bytes!);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();

      final existing = customCards.state.customizations[role];
      final edited = await Navigator.push<PhotoCropEditorResult>(
        context,
        MaterialPageRoute<PhotoCropEditorResult>(
          builder: (_) => PhotoCropEditorScreen(
            role: role,
            sourceBytes: pickResult.bytes!,
            initialZoom: existing?.cropScale ?? 1.0,
            initialPanX: existing?.cropOffsetX ?? 0.0,
            initialPanY: existing?.cropOffsetY ?? 0.0,
            allowRetake: source == PhotoSelectionSource.camera,
            photoPickerService: _picker,
          ),
        ),
      );
      if (edited == null || !context.mounted) return;

      await customCards.saveCustomPortrait(
        role: role,
        processed: edited.processed,
        cropScale: edited.zoom,
        cropOffsetX: edited.panX,
        cropOffsetY: edited.panY,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved custom ${RoleCatalog.of(role).displayName} portrait!',
            ),
            backgroundColor: const Color(0xFF1B5E20),
          ),
        );
      }
    } on CustomCardImageException catch (e) {
      if (context.mounted) {
        await _showFriendlyAlert(
          context,
          title: 'Invalid Photo',
          message: e.message,
        );
      }
    } catch (_) {
      if (context.mounted) {
        await _showFriendlyAlert(
          context,
          title: 'Could Not Load Photo',
          message: 'Please choose a valid JPG, PNG, or WebP photograph.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showFriendlyAlert(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF230C3E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RoyalTheme.royalGold, width: 1.4),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: RoyalTheme.brightGold,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(color: RoyalTheme.creamText, fontSize: 13.5),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetAll(
    BuildContext context,
    CustomCardController customCards,
  ) async {
    if (!customCards.hasAnyCustomizations) return;
    GameScope.of(context).playUiClick();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF230C3E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RoyalTheme.royalGold, width: 1.4),
        ),
        title: const Text(
          'Reset All Custom Cards?',
          style: TextStyle(
            color: RoyalTheme.brightGold,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: const Text(
          'This will remove all saved custom portraits and restore original royal card illustrations. Your profile, audio settings, and scores stay safe.',
          style: TextStyle(color: RoyalTheme.creamText, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: RoyalTheme.mutedLavender),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RoyalTheme.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset All'),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await customCards.resetAllCustomizations();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Restored all royal cards to original artwork.'),
          ),
        );
      }
    }
  }

  void _openRoleCustomizerSheet(BuildContext context, RoleType role) {
    GameScope.of(context).playUiClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1D0936),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: RoyalTheme.royalGold, width: 1.4),
      ),
      builder: (sheetCtx) => _RolePreviewActionSheet(
        role: role,
        onPickGallery: () async {
          Navigator.pop(sheetCtx);
          await _pickAndEditPhoto(
            context,
            role,
            PhotoSelectionSource.gallery,
          );
        },
        onRestoreOriginal: () async {
          Navigator.pop(sheetCtx);
          await CustomCardScope.of(context).removeCustomPortrait(role);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Restored original ${RoleCatalog.of(role).displayName} card.',
                ),
              ),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customCards = CustomCardScope.of(context);
    final deckState = customCards.state;
    final visibleRoles = _visibleRoles;

    return RoyalScaffold(
      title: 'Custom Photo Cards',
      scene: PalaceScene.royalCourtReveal,
      actions: [
        if (deckState.hasAnyCustomizations)
          IconButton(
            key: const ValueKey('custom_cards_reset_all_button'),
            tooltip: 'Reset All Customizations',
            icon: const Icon(
              Icons.restart_alt_rounded,
              color: RoyalTheme.crimsonAlert,
            ),
            onPressed: _busy
                ? null
                : () => _confirmResetAll(context, customCards),
          ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact Mixed Cards status + Default Cards toggle (no 3-mode selector card)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: RoyalTheme.brightGold,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${deckState.savedCount}/8 customized',
                    style: const TextStyle(
                      color: RoyalTheme.creamText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Text(
                  'Default Cards',
                  style: TextStyle(
                    color: RoyalTheme.mutedLavender,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Switch.adaptive(
                  key: const ValueKey('default_cards_toggle'),
                  value: deckState.mode == CardCustomizationMode.defaultCards,
                  onChanged: _busy
                      ? null
                      : (useDefault) {
                          GameScope.of(context).playUiClick();
                          customCards.setMode(
                            useDefault
                                ? CardCustomizationMode.defaultCards
                                : CardCustomizationMode.mixedCards,
                          );
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Player Count Role Filter
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  key: const ValueKey('role_filter_all'),
                  label: const Text('All 8 Roles'),
                  selected: _filterPlayerCount == null,
                  selectedColor: RoyalTheme.royalGold,
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _filterPlayerCount == null
                        ? RoyalTheme.deepPurple
                        : RoyalTheme.creamText,
                  ),
                  onSelected: (_) {
                    GameScope.of(context).playUiClick();
                    setState(() => _filterPlayerCount = null);
                  },
                ),
                const SizedBox(width: 6),
                for (var count = GameConstants.minPlayers;
                    count <= GameConstants.maxPlayers;
                    count++) ...[
                  ChoiceChip(
                    key: ValueKey('role_filter_${count}p'),
                    label: Text('${count}P Match'),
                    selected: _filterPlayerCount == count,
                    selectedColor: RoyalTheme.royalGold,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _filterPlayerCount == count
                          ? RoyalTheme.deepPurple
                          : RoyalTheme.creamText,
                    ),
                    onSelected: (_) {
                      GameScope.of(context).playUiClick();
                      setState(() => _filterPlayerCount = count);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Role Cards Grid
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final crossAxisCount = w >= 720
                    ? 4
                    : w >= 480
                        ? 3
                        : 2;

                return GridView.builder(
                  itemCount: visibleRoles.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.56,
                  ),
                  itemBuilder: (context, index) {
                    final role = visibleRoles[index];
                    final def = RoleCatalog.of(role);
                    final saved = deckState.customizations[role];
                    final isCustomized = saved != null;
                    final isMixedMode =
                        deckState.mode != CardCustomizationMode.defaultCards;
                    final savedImage = customCards.savedPortraitForRole(role);
                    final isActive = deckState.resolveForRole(role) != null;

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('custom_card_tile_${role.name}'),
                        onTap: _busy
                            ? null
                            : () => _openRoleCustomizerSheet(context, role),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              Expanded(
                                child: AspectRatio(
                                  aspectRatio: RoyalRoleCard.cardAspectRatio,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: RoyalCardFaceArtwork(
                                      role: role,
                                      customPortrait:
                                          isActive ? savedImage : null,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                def.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (isMixedMode && isCustomized)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      saved.enabledInMixed
                                          ? 'Custom On'
                                          : 'Original',
                                      style: TextStyle(
                                        color: saved.enabledInMixed
                                            ? RoyalTheme.emeraldSuccess
                                            : RoyalTheme.mutedLavender,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    SizedBox(
                                      height: 24,
                                      child: Switch.adaptive(
                                        key: ValueKey(
                                          'mixed_toggle_${role.name}',
                                        ),
                                        value: saved.enabledInMixed,
                                        onChanged: _busy
                                            ? null
                                            : (val) => customCards
                                                .setRoleEnabledInMixed(
                                                  role,
                                                  val,
                                                ),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isCustomized
                                        ? RoyalTheme.emeraldSuccess
                                            .withValues(alpha: 0.20)
                                        : Colors.black.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: isCustomized
                                          ? RoyalTheme.emeraldSuccess
                                          : Colors.white24,
                                    ),
                                  ),
                                  child: Text(
                                    isCustomized
                                        ? (deckState.mode ==
                                                CardCustomizationMode
                                                    .defaultCards
                                            ? 'Saved (Paused)'
                                            : 'Custom Photo')
                                        : 'Tap to Customize',
                                    style: TextStyle(
                                      color: isCustomized
                                          ? RoyalTheme.emeraldSuccess
                                          : RoyalTheme.mutedLavender,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RolePreviewActionSheet extends StatefulWidget {
  const _RolePreviewActionSheet({
    required this.role,
    required this.onPickGallery,
    required this.onRestoreOriginal,
  });

  final RoleType role;
  final Future<void> Function() onPickGallery;
  final Future<void> Function() onRestoreOriginal;

  @override
  State<_RolePreviewActionSheet> createState() =>
      _RolePreviewActionSheetState();
}

class _RolePreviewActionSheetState extends State<_RolePreviewActionSheet> {
  bool _previewOriginal = false;

  @override
  Widget build(BuildContext context) {
    final customCards = CustomCardScope.of(context);
    final def = RoleCatalog.of(widget.role);
    final savedImage = customCards.savedPortraitForRole(widget.role);
    final hasCustom = savedImage != null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${def.displayName} (${def.pointsLabel})',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: RoyalTheme.brightGold,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            if (hasCustom)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChoiceChip(
                    key: const ValueKey('preview_custom_chip'),
                    label: const Text('Customized Card'),
                    selected: !_previewOriginal,
                    selectedColor: RoyalTheme.brightGold,
                    labelStyle: TextStyle(
                      color: !_previewOriginal
                          ? RoyalTheme.deepPurple
                          : RoyalTheme.creamText,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                    onSelected: (_) =>
                        setState(() => _previewOriginal = false),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const ValueKey('preview_original_chip'),
                    label: const Text('Original Art'),
                    selected: _previewOriginal,
                    selectedColor: RoyalTheme.brightGold,
                    labelStyle: TextStyle(
                      color: _previewOriginal
                          ? RoyalTheme.deepPurple
                          : RoyalTheme.creamText,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                    onSelected: (_) =>
                        setState(() => _previewOriginal = true),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 148,
                height: 265,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFFFF0A8),
                    width: 2.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: RoyalTheme.brightGold.withValues(alpha: 0.35),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: RoyalCardFaceArtwork(
                    role: widget.role,
                    customPortrait:
                        (!_previewOriginal && hasCustom) ? savedImage : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            RoyalPrimaryButton(
              key: const ValueKey('custom_pick_gallery_button'),
              label: hasCustom ? 'Replace from Gallery' : 'Choose from Gallery',
              icon: Icons.photo_library_rounded,
              onPressed: widget.onPickGallery,
            ),
            if (hasCustom) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                key: const ValueKey('custom_restore_original_button'),
                onPressed: widget.onRestoreOriginal,
                icon: const Icon(
                  Icons.restore_rounded,
                  color: RoyalTheme.crimsonAlert,
                ),
                label: const Text(
                  'Remove Photo & Restore Original',
                  style: TextStyle(
                    color: RoyalTheme.crimsonAlert,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
