import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../core/models/avatar_catalog.dart';
import '../../core/models/bot_models.dart';
import '../../core/models/custom_card_models.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/bot_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Allows configuring Game Mode (Friends / Play with AI / Custom), 4–8 total players,
/// human/bot slot filling, character avatars, names, and seat order.
class PlayerSetupScreen extends StatefulWidget {
  const PlayerSetupScreen({super.key});

  @override
  State<PlayerSetupScreen> createState() => _PlayerSetupScreenState();
}

class _PlayerSetupScreenState extends State<PlayerSetupScreen> {
  LocalMatchMode _matchMode = LocalMatchMode.friends;
  int _playerCount = GameConstants.minPlayers;
  int _humanCount = GameConstants.minPlayers;

  late final List<TextEditingController> _nameControllers;
  late final List<String> _selectedAvatarIds;
  String? _validationError;
  bool _initializedFromState = false;

  @override
  void initState() {
    super.initState();
    _nameControllers = List<TextEditingController>.generate(
      GameConstants.maxPlayers,
      (_) => TextEditingController(),
      growable: false,
    );
    _selectedAvatarIds = List<String>.generate(
      GameConstants.maxPlayers,
      (i) => AvatarCatalog.defaultAvatarFor(i).id,
      growable: false,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromState) {
      _initializedFromState = true;
      final controller = GameScope.of(context);

      final state = controller.state;
      final existingPlayers = state.players;
      if (existingPlayers.isNotEmpty) {
        _playerCount = existingPlayers.length.clamp(
          GameConstants.minPlayers,
          GameConstants.maxPlayers,
        );
        final humans = existingPlayers.where((p) => !p.isBot).length;
        final bots = existingPlayers.where((p) => p.isBot).length;
        if (bots == 0) {
          _matchMode = LocalMatchMode.friends;
          _humanCount = _playerCount;
        } else if (humans == 1) {
          _matchMode = LocalMatchMode.aiOnly;
          _humanCount = 1;
        } else {
          _matchMode = LocalMatchMode.custom;
          _humanCount = humans.clamp(1, _playerCount);
        }

        for (var i = 0;
            i < existingPlayers.length && i < GameConstants.maxPlayers;
            i++) {
          final p = existingPlayers[i];
          _nameControllers[i].text = p.name;
          if (p.avatarId != null) {
            _selectedAvatarIds[i] = p.avatarId!;
          } else if (p.avatarRole != null) {
            _selectedAvatarIds[i] = p.avatarRole!.name;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _nameControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  int get _effectiveHumanCount {
    switch (_matchMode) {
      case LocalMatchMode.friends:
        return _playerCount;
      case LocalMatchMode.aiOnly:
        return 1;
      case LocalMatchMode.custom:
        return _humanCount.clamp(1, _playerCount);
    }
  }

  int get _effectiveBotCount => (_playerCount - _effectiveHumanCount).clamp(0, _playerCount);

  void _selectMatchMode(LocalMatchMode mode) {
    GameScope.of(context).playUiClick();
    setState(() {
      _matchMode = mode;
      if (mode == LocalMatchMode.friends) {
        _humanCount = _playerCount;
      } else if (mode == LocalMatchMode.aiOnly) {
        _humanCount = 1;
      } else {
        if (_humanCount >= _playerCount) {
          _humanCount = (_playerCount - 1).clamp(1, _playerCount);
        }
      }
      _applyBotSlotDefaults();
      _validationError = null;
    });
  }

  void _applyBotSlotDefaults() {
    final usedNames = <String>{};
    final usedAvatars = <String>{};
    final humans = _effectiveHumanCount;
    for (var i = 0; i < humans; i++) {
      final raw = _nameControllers[i].text.trim();
      usedNames.add((raw.isEmpty ? GameConstants.defaultPlayerName(i) : raw).toLowerCase());
      usedAvatars.add(_selectedAvatarIds[i]);
    }
    for (var b = 0; b < _playerCount - humans; b++) {
      final seat = humans + b;
      // Assign distinct bot avatars by default when slots convert from human defaults.
      if (_selectedAvatarIds[seat] == AvatarCatalog.defaultAvatarFor(seat).id) {
        _selectedAvatarIds[seat] =
            BotRosterCatalog.nextAvatar(b, usedAvatars).id;
      }
      usedNames.length; // keep lint clean
    }
  }

  List<String> _currentRawNames() {
    return List<String>.generate(
      _playerCount,
      (index) => _nameControllers[index].text,
      growable: false,
    );
  }

  void _updatePlayerCount(int count) {
    if (count < GameConstants.minPlayers || count > GameConstants.maxPlayers) {
      return;
    }
    GameScope.of(context).playUiClick();
    setState(() {
      _playerCount = count;
      if (_matchMode == LocalMatchMode.friends) {
        _humanCount = count;
      } else if (_matchMode == LocalMatchMode.aiOnly) {
        _humanCount = 1;
      } else if (_humanCount > count) {
        _humanCount = count;
      }
      _applyBotSlotDefaults();
      _validationError = null;
    });
  }

  void _updateHumanCount(int count) {
    final clamped = count.clamp(1, _playerCount);
    GameScope.of(context).playUiClick();
    setState(() {
      _humanCount = clamped;
      _applyBotSlotDefaults();
      _validationError = null;
    });
  }

  void _moveSeat(int index, int delta) {
    final targetIndex = index + delta;
    if (targetIndex < 0 || targetIndex >= _playerCount) return;

    GameScope.of(context).playUiClick();
    setState(() {
      final currentText = _nameControllers[index].text;
      _nameControllers[index].text = _nameControllers[targetIndex].text;
      _nameControllers[targetIndex].text = currentText;

      final currentAvatar = _selectedAvatarIds[index];
      _selectedAvatarIds[index] = _selectedAvatarIds[targetIndex];
      _selectedAvatarIds[targetIndex] = currentAvatar;

      _validationError = null;
    });
  }

  Future<void> _pickAvatar(int seatIndex) async {
    final controller = GameScope.of(context);
    controller.playUiClick();

    String currentCategory = 'All';

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF510031E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final avatarsToShow = currentCategory == 'All'
                ? AvatarCatalog.all
                : AvatarCatalog.all
                    .where((a) => a.category == currentCategory)
                    .toList(growable: false);

            return SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Choose Avatar for Seat ${seatIndex + 1}',
                        style: const TextStyle(
                          color: RoyalTheme.royalGold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: AvatarCatalog.categories.map((cat) {
                            final isCatSelected = cat == currentCategory;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: isCatSelected,
                                selectedColor: RoyalTheme.royalGold,
                                backgroundColor:
                                    Colors.black.withValues(alpha: 0.40),
                                side: BorderSide(
                                  color: isCatSelected
                                      ? RoyalTheme.brightGold
                                      : RoyalTheme.royalGold
                                          .withValues(alpha: 0.35),
                                ),
                                labelStyle: TextStyle(
                                  color: isCatSelected
                                      ? const Color(0xFF1F093D)
                                      : RoyalTheme.creamText,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                                onSelected: (_) {
                                  setSheetState(() {
                                    currentCategory = cat;
                                  });
                                },
                              ),
                            );
                          }).toList(growable: false),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: GridView.builder(
                          itemCount: avatarsToShow.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.82,
                          ),
                          itemBuilder: (context, i) {
                            final item = avatarsToShow[i];
                            final isSelected =
                                _selectedAvatarIds[seatIndex] == item.id;

                            return InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => Navigator.pop(sheetContext, item.id),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RoyalCharacterPortrait(
                                    avatarId: item.id,
                                    size: 58,
                                    isHighlighted: isSelected,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isSelected
                                          ? RoyalTheme.brightGold
                                          : RoyalTheme.creamText,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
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
    );

    if (picked != null && mounted) {
      controller.playUiClick();
      setState(() {
        _selectedAvatarIds[seatIndex] = picked;
      });
    }
  }

  void _startGame() {
    final controller = GameScope.of(context);
    final humans = _effectiveHumanCount;
    final bots = _effectiveBotCount;

    if (bots == 0) {
      final result = controller.validatePlayers(_currentRawNames());
      if (!result.isValid) {
        setState(() => _validationError = result.errorMessage);
        return;
      }

      final playersWithAvatars = List.generate(
        result.players.length,
        (i) {
          final avatar = AvatarCatalog.find(avatarId: _selectedAvatarIds[i]);
          return result.players[i].copyWith(
            avatarId: _selectedAvatarIds[i],
            avatarRole:
                avatar?.linkedRole ?? RoleType.values[i % RoleType.values.length],
          );
        },
        growable: false,
      );

      controller.startMatch(
        playersWithAvatars,
        targetRounds: GameConstants.defaultRounds,
      );
      Navigator.pushReplacementNamed(context, AppRoutes.chitSelection);
      return;
    }

    final rawHumans = List<String>.generate(
      humans,
      (i) => _nameControllers[i].text,
      growable: false,
    );
    final humanAvatars = List<String>.generate(
      humans,
      (i) => _selectedAvatarIds[i],
      growable: false,
    );
    final rawBots = List<String>.generate(
      bots,
      (b) => _nameControllers[humans + b].text,
      growable: false,
    );
    final botAvatars = List<String>.generate(
      bots,
      (b) => _selectedAvatarIds[humans + b],
      growable: false,
    );

    final result = controller.buildMixedPlayers(
      totalPlayers: _playerCount,
      humanCount: humans,
      rawHumanNames: rawHumans,
      humanAvatarIds: humanAvatars,
      rawBotNames: rawBots,
      botAvatarIds: botAvatars,
      botDifficulty: BotDifficulty.medium,
      autoBotPersonalities: true,
    );

    if (!result.isValid) {
      setState(() => _validationError = result.errorMessage);
      return;
    }

    controller.startMatch(
      result.players,
      targetRounds: GameConstants.defaultRounds,
    );
    Navigator.pushReplacementNamed(context, AppRoutes.chitSelection);
  }

  Widget _buildModeChip(LocalMatchMode mode) {
    final isSelected = _matchMode == mode;
    return ChoiceChip(
      key: ValueKey('mode_chip_${mode.name}'),
      visualDensity: VisualDensity.compact,
      label: Text(mode.displayName),
      selected: isSelected,
      selectedColor: RoyalTheme.royalGold,
      backgroundColor: Colors.black.withValues(alpha: 0.40),
      side: BorderSide(
        color: isSelected
            ? RoyalTheme.brightGold
            : RoyalTheme.royalGold.withValues(alpha: 0.35),
      ),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF1F093D) : RoyalTheme.creamText,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
      onSelected: (_) => _selectMatchMode(mode),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RoyalScaffold(
      title: 'Match Configuration',
      scene: PalaceScene.palaceCourtyard,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                // Unified Game Mode & Player Count Card
                Card(
                  key: const ValueKey('game_mode_card'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _buildModeChip(LocalMatchMode.friends),
                            _buildModeChip(LocalMatchMode.aiOnly),
                            _buildModeChip(LocalMatchMode.custom),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Number of Players',
                                style: TextStyle(
                                  color: RoyalTheme.royalGold,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove player',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(Icons.remove_circle_outline_rounded),
                              color: RoyalTheme.royalGold,
                              onPressed: _playerCount > GameConstants.minPlayers
                                  ? () => _updatePlayerCount(_playerCount - 1)
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                '$_playerCount',
                                style: const TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Add player',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(Icons.add_circle_outline_rounded),
                              color: RoyalTheme.royalGold,
                              onPressed: _playerCount < GameConstants.maxPlayers
                                  ? () => _updatePlayerCount(_playerCount + 1)
                                  : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: GameConstants.supportedPlayerCounts.map((count) {
                            final isSelected = count == _playerCount;
                            return ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text('$count Players'),
                              selected: isSelected,
                              selectedColor: RoyalTheme.royalGold,
                              backgroundColor: Colors.black.withValues(alpha: 0.40),
                              side: BorderSide(
                                color: isSelected
                                    ? RoyalTheme.brightGold
                                    : RoyalTheme.royalGold.withValues(alpha: 0.35),
                              ),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? const Color(0xFF1F093D)
                                    : RoyalTheme.creamText,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) => _updatePlayerCount(count),
                            );
                          }).toList(growable: false),
                        ),
                        if (_matchMode != LocalMatchMode.friends) ...[
                          const Divider(height: 16),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Human Players',
                                  style: TextStyle(
                                    color: RoyalTheme.creamText,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '$_effectiveHumanCount Human${_effectiveHumanCount == 1 ? '' : 's'} + $_effectiveBotCount AI Bot${_effectiveBotCount == 1 ? '' : 's'}',
                                key: const ValueKey('setup_slot_summary'),
                                style: const TextStyle(
                                  color: RoyalTheme.brightGold,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (_matchMode == LocalMatchMode.custom) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: List<Widget>.generate(_playerCount, (idx) {
                                final h = idx + 1;
                                final isSelected = _effectiveHumanCount == h;
                                return ChoiceChip(
                                  key: ValueKey('human_count_chip_$h'),
                                  visualDensity: VisualDensity.compact,
                                  label: Text('$h Human${h == 1 ? '' : 's'}'),
                                  selected: isSelected,
                                  selectedColor: RoyalTheme.royalGold,
                                  backgroundColor:
                                      Colors.black.withValues(alpha: 0.40),
                                  side: BorderSide(
                                    color: isSelected
                                        ? RoyalTheme.brightGold
                                        : RoyalTheme.royalGold
                                            .withValues(alpha: 0.35),
                                  ),
                                  labelStyle: TextStyle(
                                    color: isSelected
                                        ? const Color(0xFF1F093D)
                                        : RoyalTheme.creamText,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  onSelected: (_) => _updateHumanCount(h),
                                );
                              }),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final customCards = CustomCardScope.of(context);
                    return Card(
                      child: ListTile(
                        key: const ValueKey('setup_custom_cards_tile'),
                        dense: true,
                        leading: const Icon(
                          Icons.style_rounded,
                          color: RoyalTheme.brightGold,
                        ),
                        title: const Text(
                          'Custom Photo Cards',
                          style: TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          '${customCards.mode.displayName} • ${customCards.state.activeCount} active',
                          style: const TextStyle(
                            color: RoyalTheme.mutedLavender,
                            fontSize: 11.5,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: RoyalTheme.royalGold,
                        ),
                        onTap: () {
                          GameScope.of(context).playUiClick();
                          Navigator.pushNamed(context, AppRoutes.customCards);
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                ...List<Widget>.generate(_playerCount, (index) {
                  final isBotSeat = index >= _effectiveHumanCount;
                  final botIndex = index - _effectiveHumanCount;
                  final defaultNameHint = isBotSeat
                      ? BotRosterCatalog.botNames[botIndex % BotRosterCatalog.botNames.length]
                      : GameConstants.defaultPlayerName(index);
                  final personality = BotRosterCatalog.defaultPersonalityForSlot(
                    botIndex.clamp(0, 10),
                  );

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => _pickAvatar(index),
                              child: Tooltip(
                                message: 'Choose avatar',
                                child: RoyalCharacterPortrait(
                                  avatarId: _selectedAvatarIds[index],
                                  size: 48,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                key: ValueKey('player_name_field_$index'),
                                controller: _nameControllers[index],
                                textInputAction: index == _playerCount - 1
                                    ? TextInputAction.done
                                    : TextInputAction.next,
                                onChanged: (_) {
                                  setState(() {
                                    _validationError = null;
                                  });
                                },
                                decoration: InputDecoration(
                                  labelText: isBotSeat
                                      ? 'Seat ${index + 1} (AI Bot)'
                                      : 'Seat ${index + 1}',
                                  hintText: defaultNameHint,
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (isBotSeat) ...[
                              const SizedBox(width: 8),
                              BotBadge(
                                profile: BotProfile(
                                  difficulty: BotDifficulty.medium,
                                  personality: personality,
                                ),
                                compact: true,
                              ),
                            ],
                            const SizedBox(width: 6),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Move seat up',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.keyboard_arrow_up),
                                  onPressed: index > 0
                                      ? () => _moveSeat(index, -1)
                                      : null,
                                ),
                                IconButton(
                                  tooltip: 'Move seat down',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.keyboard_arrow_down),
                                  onPressed: index < _playerCount - 1
                                      ? () => _moveSeat(index, 1)
                                      : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: RoyalTheme.crimsonAlert.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: RoyalTheme.crimsonAlert),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: RoyalTheme.crimsonAlert,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _validationError!,
                      style: const TextStyle(
                        color: RoyalTheme.creamText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          RoyalPrimaryButton(
            label: 'Start Game',
            icon: Icons.casino_rounded,
            onPressed: _startGame,
          ),
        ],
      ),
    );
  }
}
