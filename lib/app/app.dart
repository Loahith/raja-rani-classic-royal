import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/constants/game_constants.dart';
import '../core/controllers/account_controller.dart';
import '../core/controllers/custom_card_controller.dart';
import '../core/controllers/game_controller.dart';
import '../core/controllers/online_controller.dart';
import '../core/services/auth_service.dart';
import '../core/services/custom_card_file_store.dart';
import '../core/services/custom_card_storage.dart';
import '../core/services/profile_service.dart';
import 'routes.dart';
import 'theme.dart';

/// Provides [OnlineController] down the widget tree.
class OnlineScope extends InheritedNotifier<OnlineController> {
  const OnlineScope({
    super.key,
    required OnlineController controller,
    required super.child,
  }) : super(notifier: controller);

  static final OnlineController _fallbackController = OnlineController();

  static OnlineController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OnlineScope>();
    return scope?.notifier ?? _fallbackController;
  }
}

/// Provides [AccountController] down the widget tree.
class AccountScope extends InheritedNotifier<AccountController> {
  const AccountScope({
    super.key,
    required AccountController controller,
    required super.child,
  }) : super(notifier: controller);

  static final AccountController _fallbackController = AccountController(
    authService: InMemoryAuthService(),
    profileService: InMemoryProfileService(),
  );

  static AccountController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AccountScope>();
    return scope?.notifier ?? _fallbackController;
  }
}

/// Provides [CustomCardController] down the widget tree.
class CustomCardScope extends InheritedNotifier<CustomCardController> {
  const CustomCardScope({
    super.key,
    required CustomCardController controller,
    required super.child,
  }) : super(notifier: controller);

  static final CustomCardController _fallbackController = CustomCardController(
    storage: InMemoryCustomCardStorage(),
    fileStore: InMemoryCustomCardFileStore(),
  );

  static CustomCardController of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<CustomCardScope>();
    return scope?.notifier ?? _fallbackController;
  }

  static CustomCardController? maybeOf(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<CustomCardScope>();
    return scope?.notifier;
  }
}

/// Provides [GameController] down the widget tree with zero external dependencies.
class GameScope extends InheritedNotifier<GameController> {
  const GameScope({
    super.key,
    required GameController controller,
    required super.child,
  }) : super(notifier: controller);

  static GameController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'No GameScope found in widget tree.');
    return scope!.notifier!;
  }
}

/// Root Material 3 widget for RAJA RANI : CLASSIC ROYAL.
class RajaRaniApp extends StatefulWidget {
  const RajaRaniApp({
    super.key,
    this.controller,
    this.accountController,
    this.onlineController,
    this.customCardController,
    this.initialRoute,
  });

  final GameController? controller;
  final AccountController? accountController;
  final OnlineController? onlineController;
  final CustomCardController? customCardController;
  final String? initialRoute;

  @override
  State<RajaRaniApp> createState() => _RajaRaniAppState();
}

class _RajaRaniAppState extends State<RajaRaniApp> with WidgetsBindingObserver {
  late final GameController _controller;
  late final AccountController _accountController;
  late final OnlineController _onlineController;
  late final CustomCardController _customCardController;
  late final bool _ownsController;
  late final bool _ownsAccountController;
  late final bool _ownsOnlineController;
  late final bool _ownsCustomCardController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? GameController();

    _ownsAccountController = widget.accountController == null;
    _accountController = widget.accountController ?? AccountController();
    _accountController.initialize();

    _ownsOnlineController = widget.onlineController == null;
    _onlineController = widget.onlineController ?? OnlineController();

    _ownsCustomCardController = widget.customCardController == null;
    _customCardController = widget.customCardController ?? CustomCardController();
    if (!_customCardController.isInitialized) {
      unawaited(_customCardController.initialize());
    }

    // Attempt opening music immediately and also after loading persisted prefs.
    _controller.notifyInteraction();
    if (!_controller.settingsLoaded) {
      _controller.initialize();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.notifyInteraction();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _controller.stopMusicOnClose();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller.stopMusicOnClose();
      _controller.dispose();
    }
    if (_ownsAccountController) {
      _accountController.dispose();
    }
    if (_ownsOnlineController) {
      _onlineController.dispose();
    }
    if (_ownsCustomCardController) {
      _customCardController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomCardScope(
      controller: _customCardController,
      child: OnlineScope(
        controller: _onlineController,
        child: AccountScope(
          controller: _accountController,
          child: GameScope(
            controller: _controller,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) =>
                  _controller.notifyInteraction(fromUserGesture: true),
              onPointerUp: (_) =>
                  _controller.notifyInteraction(fromUserGesture: true),
              child: MaterialApp(
                title: GameConstants.gameTitle,
                debugShowCheckedModeBanner: false,
                theme: RoyalTheme.buildTheme(),
                initialRoute: widget.initialRoute ??
                    (widget.controller != null ? AppRoutes.home : AppRoutes.loading),
                onGenerateRoute: AppRoutes.onGenerateRoute,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
