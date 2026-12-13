import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/app/routes.dart';
import 'package:raja_rani_classic_royal/core/controllers/account_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/models/app_settings.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/auth_service.dart';
import 'package:raja_rani_classic_royal/core/services/profile_service.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/auth/login_screen.dart';
import 'package:raja_rani_classic_royal/features/profile/avatar_selection_screen.dart';
import 'package:raja_rani_classic_royal/features/profile/edit_profile_screen.dart';
import 'package:raja_rani_classic_royal/features/settings/settings_screen.dart';

void main() {
  group('Stage 5 — Account & Authentication Unit Tests', () {
    late InMemoryProfileService profileService;
    late InMemoryAuthService authService;
    late AccountController accountController;

    setUp(() async {
      profileService = InMemoryProfileService();
      authService = InMemoryAuthService(profileService: profileService);
      accountController = AccountController(
        authService: authService,
        profileService: profileService,
      );
      await accountController.initialize();
    });

    test('Validation helpers validate email, password, username, and display name', () {
      // Email validation
      expect(accountController.validateEmail(''), isNotNull);
      expect(accountController.validateEmail('invalid_email'), isNotNull);
      expect(accountController.validateEmail('user@test.com'), isNull);

      // Password validation
      expect(accountController.validatePassword(''), isNotNull);
      expect(accountController.validatePassword('12345'), isNotNull);
      expect(accountController.validatePassword('secret123'), isNull);

      // Password confirmation
      expect(accountController.validateConfirmPassword('pass123', 'pass999'), isNotNull);
      expect(accountController.validateConfirmPassword('pass123', 'pass123'), isNull);

      // Username validation
      expect(accountController.validateUsername(''), isNotNull);
      expect(accountController.validateUsername('ab'), isNotNull); // too short
      expect(accountController.validateUsername('a' * 25), isNotNull); // too long
      expect(accountController.validateUsername('user name'), isNotNull); // space
      expect(accountController.validateUsername('royal_hero_1'), isNull);

      // Display name validation
      expect(accountController.validateDisplayName(''), isNotNull);
      expect(accountController.validateDisplayName('a' * 33), isNotNull);
      expect(accountController.validateDisplayName('Maharaja Vikram'), isNull);
    });

    test('Registration creates user account and profile with avatar', () async {
      final result = await accountController.signUp(
        email: 'vikram@palace.com',
        password: 'password123',
        username: 'vikram_king',
        displayName: 'Raja Vikram',
        avatarId: 'raja',
      );

      expect(result.isSuccess, isTrue);
      expect(accountController.isAuthenticated, isTrue);
      expect(accountController.profile?.username, 'vikram_king');
      expect(accountController.profile?.displayName, 'Raja Vikram');
      expect(accountController.profile?.avatarId, 'raja');
      expect(accountController.profile?.email, 'vikram@palace.com');
    });

    test('Prevents duplicate username during registration', () async {
      final first = await accountController.signUp(
        email: 'user1@test.com',
        password: 'password123',
        username: 'unique_user',
        displayName: 'First User',
      );
      expect(first.isSuccess, isTrue);

      // Sign out first
      await accountController.signOut();
      expect(accountController.isGuest, isTrue);

      // Second user attempts to register with same username
      final second = await accountController.signUp(
        email: 'user2@test.com',
        password: 'password123',
        username: 'unique_user',
        displayName: 'Second User',
      );
      expect(second.isSuccess, isFalse);
      expect(second.errorMessage, contains('already taken'));
    });

    test('Login authenticates with valid credentials and rejects invalid ones', () async {
      await accountController.signUp(
        email: 'rani@palace.com',
        password: 'royal_password',
        username: 'rani_padmavati',
        displayName: 'Rani Padmavati',
        avatarId: 'rani',
      );
      await accountController.signOut();
      expect(accountController.isGuest, isTrue);

      // Invalid password
      final failResult = await accountController.signIn(
        email: 'rani@palace.com',
        password: 'wrong_password',
      );
      expect(failResult.isSuccess, isFalse);
      expect(accountController.isGuest, isTrue);

      // Valid credentials
      final successResult = await accountController.signIn(
        email: 'rani@palace.com',
        password: 'royal_password',
      );
      expect(successResult.isSuccess, isTrue);
      expect(accountController.isAuthenticated, isTrue);
      expect(accountController.profile?.username, 'rani_padmavati');
      expect(accountController.profile?.avatarId, 'rani');
    });

    test('Profile updates modify display name, handle, and avatar', () async {
      await accountController.signUp(
        email: 'player@palace.com',
        password: 'password123',
        username: 'old_handle',
        displayName: 'Old Name',
        avatarId: 'soldier',
      );

      final updateResult = await accountController.updateProfile(
        displayName: 'New Champion Name',
        username: 'new_handle',
        avatarId: 'tom',
      );

      expect(updateResult.isSuccess, isTrue);
      expect(accountController.profile?.displayName, 'New Champion Name');
      expect(accountController.profile?.username, 'new_handle');
      expect(accountController.profile?.avatarId, 'tom');
    });

    test('Password reset request succeeds', () async {
      final resetResult = await accountController.sendPasswordResetEmail('test@palace.com');
      expect(resetResult.isSuccess, isTrue);
    });
  });

  group('Stage 5 — UI & Screen Integration Tests', () {
    late InMemoryProfileService profileService;
    late InMemoryAuthService authService;
    late AccountController accountController;
    late GameController gameController;

    setUp(() async {
      profileService = InMemoryProfileService();
      authService = InMemoryAuthService(profileService: profileService);
      accountController = AccountController(
        authService: authService,
        profileService: profileService,
      );
      await accountController.initialize();

      gameController = GameController(
        settingsStorage: InMemorySettingsStorage(const AppSettings()),
        audioService: NoopAudioService(),
      );
      await gameController.initialize();
    });

    testWidgets('LoadingScreen presents royal loader and routes to LoginScreen when unauthenticated', (tester) async {
      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.loading,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );
      // Verify royal splash elements are rendered
      expect(find.byKey(const ValueKey('splash_title')), findsOneWidget);
      expect(find.byKey(const ValueKey('splash_loading_indicator')), findsOneWidget);

      // Advance past splash duration (3s default)
      await tester.pump(const Duration(milliseconds: 3100));
      await tester.pump(const Duration(milliseconds: 300));

      // Unauthenticated player lands on LoginScreen with only Google and Guest options
      expect(find.byKey(const ValueKey('login_google_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('play_as_guest_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('login_email_field')), findsNothing);
      expect(find.byKey(const ValueKey('login_facebook_button')), findsNothing);
      expect(find.byKey(const ValueKey('nav_register_button')), findsNothing);
    });

    testWidgets('LoadingScreen routes directly to HomeScreen front page when authenticated', (tester) async {
      // Seed authenticated session
      await accountController.signUp(
        email: 'monarch@court.com',
        password: 'password123',
        username: 'monarch',
        displayName: 'Royal Monarch',
      );

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.loading,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 3100));
      await tester.pump(const Duration(milliseconds: 400));

      // Authenticated player lands on HomeScreen front page
      expect(find.byKey(const ValueKey('home_front_artwork')), findsOneWidget);
      expect(find.text('Royal Monarch'), findsOneWidget);
    });

    testWidgets('LoginScreen renders exclusively Login with Google and Play as Guest options', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: const MaterialApp(home: LoginScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Player Login'), findsOneWidget);
      expect(find.byKey(const ValueKey('login_google_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('play_as_guest_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('login_email_field')), findsNothing);
      expect(find.byKey(const ValueKey('login_password_field')), findsNothing);
      expect(find.byKey(const ValueKey('login_submit_button')), findsNothing);
      expect(find.byKey(const ValueKey('login_facebook_button')), findsNothing);
      expect(find.byKey(const ValueKey('nav_register_button')), findsNothing);
    });

    testWidgets('LoginScreen Google login button authenticates and navigates to front page', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.login,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('login_google_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(accountController.isAuthenticated, isTrue);
      expect(accountController.profile?.displayName, 'Google Knight');
      // Navigates to front page (HomeScreen)
      expect(find.byKey(const ValueKey('home_front_artwork')), findsOneWidget);
    });

    testWidgets('LoginScreen Play as Guest button navigates to front page', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.login,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('play_as_guest_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(accountController.isGuest, isTrue);
      // Navigates to front page (HomeScreen)
      expect(find.byKey(const ValueKey('home_front_artwork')), findsOneWidget);
    });

    testWidgets('ProfileScreen renders details and provides logout', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // Seed account
      await accountController.signUp(
        email: 'hero@palace.com',
        password: 'password123',
        username: 'super_hero',
        displayName: 'Super Hero',
        avatarId: 'ironman',
      );

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.profile,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Super Hero'), findsOneWidget);
      expect(find.text('@super_hero'), findsOneWidget);
      expect(find.text('hero@palace.com'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile_edit_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile_change_avatar_button')), findsNothing);
      expect(find.byKey(const ValueKey('profile_account_settings_button')), findsNothing);
      expect(find.byKey(const ValueKey('profile_logout_button')), findsOneWidget);

      // Tap logout -> dialog appears
      await tester.tap(find.byKey(const ValueKey('profile_logout_button')));
      await tester.pumpAndSettle();
      expect(find.text('Sign Out?'), findsOneWidget);

      await tester.tap(find.text('Sign Out').last);
      await tester.pumpAndSettle();
      expect(accountController.isGuest, isTrue);
      expect(find.byKey(const ValueKey('login_google_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('play_as_guest_button')), findsOneWidget);
    });

    testWidgets('EditProfileScreen updates user display name', (tester) async {
      await accountController.signUp(
        email: 'edit@palace.com',
        password: 'password123',
        username: 'editor_user',
        displayName: 'Original Display',
      );

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: const MaterialApp(home: EditProfileScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('edit_display_name_field')),
        'Updated Display Name',
      );
      await tester.tap(find.byKey(const ValueKey('edit_save_button')));
      await tester.pumpAndSettle();

      expect(accountController.profile?.displayName, 'Updated Display Name');
    });

    testWidgets('AvatarSelectionScreen allows choosing cartoon and royal avatars', (tester) async {
      await accountController.signUp(
        email: 'avatar@palace.com',
        password: 'password123',
        username: 'avatar_user',
        displayName: 'Avatar User',
        avatarId: 'raja',
      );

      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: const MaterialApp(home: AvatarSelectionScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Avatar'), findsOneWidget);
      expect(find.text('Category: Royal Classic'), findsOneWidget);

      // Select Tom & Jerry category
      await tester.tap(find.byKey(const ValueKey('avatar_category_Tom & Jerry')));
      await tester.pumpAndSettle();

      // Tap jerry avatar
      await tester.tap(find.byKey(const ValueKey('avatar_item_jerry')));
      await tester.pumpAndSettle();

      // Confirm avatar
      await tester.tap(find.byKey(const ValueKey('confirm_avatar_button')));
      await tester.pumpAndSettle();

      expect(accountController.profile?.avatarId, 'jerry');
    });

    testWidgets('HomeScreen reflects guest vs authenticated status and launches offline match', (tester) async {
      // 1. In Guest mode: Home screen displays "Log In" pill badge
      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: MaterialApp(
              initialRoute: AppRoutes.home,
              onGenerateRoute: AppRoutes.onGenerateRoute,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byKey(const ValueKey('home_account_badge')), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);

      // Guest can immediately start game without sign in
      await tester.tap(find.byKey(const ValueKey('home_play_button')));
      await tester.pumpAndSettle();
      expect(find.text('Match Configuration'), findsOneWidget);
    });

    testWidgets('SettingsScreen displays preserved audio toggles without account card', (tester) async {
      await tester.pumpWidget(
        AccountScope(
          controller: accountController,
          child: GameScope(
            controller: gameController,
            child: const MaterialApp(home: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Royal Account & Profile'), findsNothing);
      expect(find.byKey(const ValueKey('settings_account_card')), findsNothing);
      expect(find.byKey(const ValueKey('settings_music_switch')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_sfx_switch')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_haptics_switch')), findsOneWidget);
    });
  });
}
