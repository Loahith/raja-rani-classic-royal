import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/avatar_catalog.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Full-screen avatar selection gallery supporting royal roles and cartoon categories.
class AvatarSelectionScreen extends StatefulWidget {
  const AvatarSelectionScreen({super.key, this.initialAvatarId});

  final String? initialAvatarId;

  @override
  State<AvatarSelectionScreen> createState() => _AvatarSelectionScreenState();
}

class _AvatarSelectionScreenState extends State<AvatarSelectionScreen> {
  late String _selectedAvatarId;
  String _selectedCategory = 'All';
  bool _isSaving = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final profile = AccountScope.of(context).profile;
      _selectedAvatarId = widget.initialAvatarId ?? profile?.avatarId ?? 'raja';
    }
  }

  Future<void> _handleConfirm() async {
    final accountController = AccountScope.of(context);
    GameScope.of(context).playUiClick();

    if (accountController.isAuthenticated) {
      setState(() => _isSaving = true);
      final result = await accountController.changeAvatar(_selectedAvatarId);
      if (!mounted) return;
      setState(() => _isSaving = false);

      if (result.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile avatar updated!'),
            backgroundColor: Color(0xFF1B5E20),
          ),
        );
      }
    }

    Navigator.pop(context, _selectedAvatarId);
  }

  @override
  Widget build(BuildContext context) {
    final selectedAvatar = AvatarCatalog.find(avatarId: _selectedAvatarId);

    final filteredAvatars = _selectedCategory == 'All'
        ? AvatarCatalog.all
        : AvatarCatalog.all
            .where((a) => a.category == _selectedCategory)
            .toList(growable: false);

    return RoyalScaffold(
      title: 'Select Avatar',
      scene: PalaceScene.palaceCourtyard,
      body: Column(
        children: [
          // Top Preview Card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: RoyalTheme.royalGold.withValues(alpha: 0.4),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    RoyalCharacterPortrait(
                      avatarId: _selectedAvatarId,
                      size: 64,
                      isHighlighted: true,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedAvatar?.name ?? 'Royal Character',
                            style: const TextStyle(
                              color: RoyalTheme.creamText,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Category: ${selectedAvatar?.category ?? "Royal"}',
                            style: const TextStyle(
                              color: RoyalTheme.brightGold,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      key: const ValueKey('confirm_avatar_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: RoyalTheme.brightGold,
                        foregroundColor: const Color(0xFF1F093D),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      onPressed: _isSaving ? null : _handleConfirm,
                      child: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Choose',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Category Chips Bar
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: AvatarCatalog.categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = AvatarCatalog.categories[index];
                final isSelected = category == _selectedCategory;
                return ChoiceChip(
                  key: ValueKey('avatar_category_$category'),
                  label: Text(category),
                  selected: isSelected,
                  selectedColor: RoyalTheme.royalGold,
                  backgroundColor: Colors.black.withValues(alpha: 0.35),
                  side: BorderSide(
                    color: isSelected
                        ? RoyalTheme.brightGold
                        : RoyalTheme.royalGold.withValues(alpha: 0.35),
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? const Color(0xFF1F093D)
                        : RoyalTheme.creamText,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) {
                    GameScope.of(context).playUiClick();
                    setState(() => _selectedCategory = category);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Avatars Grid
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.82,
              ),
              itemCount: filteredAvatars.length,
              itemBuilder: (context, index) {
                final avatar = filteredAvatars[index];
                final isSelected = avatar.id == _selectedAvatarId;

                return InkWell(
                  key: ValueKey('avatar_item_${avatar.id}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    GameScope.of(context).playUiClick();
                    setState(() => _selectedAvatarId = avatar.id);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? RoyalTheme.brightGold.withValues(alpha: 0.16)
                          : Colors.black.withValues(alpha: 0.30),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? RoyalTheme.brightGold
                            : RoyalTheme.royalGold.withValues(alpha: 0.30),
                        width: isSelected ? 2.2 : 1.0,
                      ),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RoyalCharacterPortrait(
                          avatarId: avatar.id,
                          size: 52,
                          isHighlighted: isSelected,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          avatar.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isSelected
                                ? RoyalTheme.brightGold
                                : RoyalTheme.creamText,
                            fontSize: 11,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
