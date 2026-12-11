import 'package:material_ui/material_ui.dart';

import '../features/account_settings/account_settings_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/chit_selection/chit_selection_screen.dart';
import '../features/custom_cards/custom_cards_screen.dart';
import '../features/home/home_screen.dart';
import '../features/how_to_play/how_to_play_screen.dart';
import '../features/interrogation/interrogation_screen.dart';
import '../features/online/join_room_screen.dart';
import '../features/online/online_gameplay_screen.dart';
import '../features/online/online_lobby_screen.dart';
import '../features/online/online_menu_screen.dart';
import '../features/player_setup/player_setup_screen.dart';
import '../features/profile/avatar_selection_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/results/final_result_screen.dart';
import '../features/role_reveal/role_reveal_screen.dart';
import '../features/scoreboard/round_result_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/splash/loading_screen.dart';

/// Centralized route names and smooth royal screen transitions.
class AppRoutes {
  const AppRoutes._();

  static const String loading = '/loading';
  static const String home = '/';
  static const String playerSetup = '/player-setup';
  static const String chitSelection = '/chit-selection';
  static const String interrogation = '/interrogation';
  static const String roleReveal = '/role-reveal';
  static const String roundResult = '/round-result';
  static const String finalResult = '/final-result';
  static const String howToPlay = '/how-to-play';
  static const String settings = '/settings';
  static const String customCards = '/custom-cards';

  // Stage 5 Account & Profile routes
  static const String login = '/login';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String avatarSelection = '/avatar-selection';
  static const String accountSettings = '/account-settings';

  // Stage 6 Online Multiplayer routes
  static const String onlineMenu = '/online-menu';
  static const String onlineJoinRoom = '/online-join';
  static const String onlineLobby = '/online-lobby';
  static const String onlineGame = '/online-game';

  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    final Widget page;
    switch (routeSettings.name) {
      case loading:
        page = const LoadingScreen();
      case home:
        page = const HomeScreen();
      case playerSetup:
        page = const PlayerSetupScreen();
      case chitSelection:
        page = const ChitSelectionScreen();
      case interrogation:
        page = const InterrogationScreen();
      case roleReveal:
        page = const RoleRevealScreen();
      case roundResult:
        page = const RoundResultScreen();
      case finalResult:
        page = const FinalResultScreen();
      case howToPlay:
        page = const HowToPlayScreen();
      case settings:
        page = const SettingsScreen();
      case customCards:
        page = const CustomCardsScreen();

      // Stage 5 cases
      case login:
        page = const LoginScreen();
      case profile:
        page = const ProfileScreen();
      case editProfile:
        page = const EditProfileScreen();
      case avatarSelection:
        page = const AvatarSelectionScreen();
      case accountSettings:
        page = const AccountSettingsScreen();

      // Stage 6 Online Multiplayer cases
      case onlineMenu:
        page = const OnlineMenuScreen();
      case onlineJoinRoom:
        page = const JoinRoomScreen();
      case onlineLobby:
        page = const OnlineLobbyScreen();
      case onlineGame:
        page = const OnlineGameplayScreen();

      default:
        page = const HomeScreen();
    }

    return PageRouteBuilder<void>(
      settings: routeSettings,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (context, animation, _, child) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
