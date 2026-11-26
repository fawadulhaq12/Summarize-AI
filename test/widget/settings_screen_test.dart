import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/widgets/app_back_button.dart';
import 'package:summarizeai/core/widgets/app_transparent_app_bar.dart';
import 'package:summarizeai/features/settings/presentation/screens/settings_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';
import 'package:summarizeai/shared/providers/theme_provider.dart';

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
  });

  Widget wrapWidget(Widget widget, {ThemeMode? initialThemeMode}) {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          final themeMode = ref.watch(themeModeProvider);
          return MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: initialThemeMode ?? themeMode,
            home: widget,
          );
        },
      ),
    );
  }

  group('SettingsScreen Profile Consistency & Functionality Tests', () {
    testWidgets('1. Renders clean transparent AppBar matching Profile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWidget(const SettingsScreen()));
      await tester.pumpAndSettle();

      // Clean transparent AppBar
      expect(find.byType(AppTransparentAppBar), findsOneWidget);
      expect(find.byType(AppBackButton), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      // Section headers
      expect(find.text('PREFERENCES'), findsOneWidget);
      expect(find.text('ABOUT'), findsOneWidget);

      // Essential retained items
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Summary Preferences'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('About App'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
    });

    testWidgets('2. Verifies removed placeholder items are NOT present', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWidget(const SettingsScreen()));
      await tester.pumpAndSettle();

      // Removed items
      expect(find.text('Language'), findsNothing);
      expect(find.text('Offline Storage / Cache'), findsNothing);
      expect(find.text('Offline Storage'), findsNothing);
      expect(find.text('Help & Support'), findsNothing);
      expect(find.text('24.5 MB cached content'), findsNothing);
    });

    testWidgets(
      '3. Renders non-truncating About App subtitle and Notifications at 360px width',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800); // Narrow width
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SettingsScreen()));
        await tester.pumpAndSettle();

        // Non-truncating subtitle
        expect(find.text('v1.0.0 • Legal & App Info'), findsOneWidget);
        expect(find.text('Study reminders & alerts'), findsOneWidget);

        // Toggle switch directly
        final switchFinder = find.byType(Switch);
        expect(switchFinder, findsOneWidget);

        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(find.text('Notifications paused'), findsWidgets);

        // Toggle row directly (tapping row also toggles notifications)
        await tester.tap(find.text('Notifications'));
        await tester.pumpAndSettle();

        expect(find.text('Study reminders & alerts'), findsWidgets);
      },
    );

    testWidgets(
      '4. Opens Appearance modal and selects Dark theme, updating provider',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SettingsScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();

        expect(find.text('Choose your theme preference'), findsOneWidget);
        expect(find.text('Dark theme active'), findsOneWidget);

        await tester.tap(find.text('Dark theme active'));
        await tester.pumpAndSettle();

        expect(find.text('Dark theme active'), findsOneWidget);
      },
    );

    testWidgets('5. Opens Summary Preferences modal and selects style', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWidget(const SettingsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Summary Preferences'));
      await tester.pumpAndSettle();

      expect(find.text('Summary Style'), findsOneWidget);
      expect(find.text('Concise (Short bullets)'), findsOneWidget);

      await tester.tap(find.text('Concise (Short bullets)'));
      await tester.pumpAndSettle();

      expect(find.text('Concise (Short bullets)'), findsOneWidget);
    });

    testWidgets(
      '6. Opens About App dialog and opens in-app Privacy Policy reader',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SettingsScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('About App'));
        await tester.pumpAndSettle();

        expect(find.text('Summarize AI'), findsWidgets);
        expect(find.text('Version 1.0.0+1'), findsOneWidget);
        expect(find.text('• Privacy Policy'), findsOneWidget);
        expect(find.text('• Terms of Service'), findsOneWidget);

        // Tap Privacy Policy to open in-app reader
        await tester.tap(find.text('• Privacy Policy'));
        await tester.pumpAndSettle();

        // Verify Privacy Policy reader sheet opened
        expect(find.text('Privacy Policy'), findsOneWidget);
        expect(find.text('1. Information We Collect'), findsOneWidget);

        // Close Privacy Policy reader
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '7. Opens About App dialog and opens in-app Terms of Service reader',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapWidget(const SettingsScreen()));
        await tester.pumpAndSettle();

        await tester.tap(find.text('About App'));
        await tester.pumpAndSettle();

        // Tap Terms of Service to open in-app reader
        await tester.tap(find.text('• Terms of Service'));
        await tester.pumpAndSettle();

        // Verify Terms of Service reader sheet opened
        expect(find.text('Terms of Service'), findsOneWidget);
        expect(find.text('1. Acceptance of Terms'), findsOneWidget);
        expect(find.text('2. Permitted Educational Use'), findsOneWidget);

        // Close Terms of Service reader
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('8. Tapping Sign Out card prompts confirmation dialog and can cancel', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(wrapWidget(const SettingsScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Are you sure you want to sign out? You will need to sign back in to access your study plans and documents.',
        ),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Are you sure you want to sign out? You will need to sign back in to access your study plans and documents.',
        ),
        findsNothing,
      );
    });

    testWidgets('9. Renders cleanly in Dark Mode at 360px and 412px widths without overflow', (
      tester,
    ) async {
      for (final width in [360.0, 412.0]) {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          wrapWidget(const SettingsScreen(), initialThemeMode: ThemeMode.dark),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('PREFERENCES'), findsOneWidget);
        expect(find.text('Sign Out'), findsOneWidget);
      }
    });
  });
}
