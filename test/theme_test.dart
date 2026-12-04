import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/account_page.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/status_card.dart';
import 'package:ligtasalert/design/widgets/status_badge.dart';
import 'package:ligtasalert/home_page.dart';
import 'package:ligtasalert/login_page.dart';
import 'package:ligtasalert/main.dart';
import 'package:ligtasalert/models/confirmed_location.dart';
import 'package:ligtasalert/pages/location_picker_page.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:ligtasalert/services/auth_service.dart';
import 'package:ligtasalert/services/campus_geofence.dart';
import 'package:ligtasalert/services/theme_controller.dart';
import 'package:ligtasalert/services/token_store.dart';

import 'home_page_test.dart' show FakeAuthService, RecordingAlertApi;
import 'test_utils.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('new installation starts light even on a dark device', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final auth = AuthService(store: MemoryTokenStore());
    addTearDown(auth.close);
    await tester.pumpWidget(LigtasApp(auth: auth));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.light,
    );
  });

  testWidgets('Account exposes Appearance and a Dark Mode switch', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AccountPage()));
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
  });

  for (final value in [null, '', 'system', 'invalid', 'light', 'dark']) {
    test(
      'preference $value restores safely without changing auth data',
      () async {
        FlutterSecureStorage.setMockInitialValues({
          if (value != null) ThemeController.preferenceKey: value,
          'ligtasalert.auth_token': 'existing-token',
        });
        final theme = ThemeController();
        addTearDown(theme.dispose);
        await theme.load();
        expect(theme.mode, value == 'dark' ? ThemeMode.dark : ThemeMode.light);
        await theme.setDark(true);
        final restarted = ThemeController();
        addTearDown(restarted.dispose);
        await restarted.load();
        expect(restarted.mode, ThemeMode.dark);
        await restarted.setDark(false);
        final lightRestart = ThemeController();
        addTearDown(lightRestart.dispose);
        await lightRestart.load();
        expect(lightRestart.mode, ThemeMode.light);
        expect(
          await const FlutterSecureStorage().read(
            key: 'ligtasalert.auth_token',
          ),
          'existing-token',
        );
      },
    );
  }

  test('read failure falls back to light', () async {
    final theme = ThemeController(storage: _FailingStorage(readFails: true));
    addTearDown(theme.dispose);
    await theme.load();
    expect(theme.mode, ThemeMode.light);
  });

  test('write failure restores the previous theme and permits retry', () async {
    final storage = _FailingStorage(writeFails: true);
    final theme = ThemeController(storage: storage);
    addTearDown(theme.dispose);
    expect(await theme.setDark(true), isFalse);
    expect(theme.mode, ThemeMode.light);
    expect(theme.saving, isFalse);
    storage.writeFails = false;
    expect(await theme.setDark(true), isTrue);
    expect(theme.mode, ThemeMode.dark);
  });

  test('pending save applies immediately and blocks racing writes', () async {
    final storage = _FailingStorage()..pendingWrite = Completer<void>();
    final theme = ThemeController(storage: storage);
    addTearDown(theme.dispose);
    final saving = theme.setDark(true);
    expect(theme.mode, ThemeMode.dark);
    expect(theme.saving, isTrue);
    expect(await theme.setDark(false), isFalse);
    storage.pendingWrite!.complete();
    expect(await saving, isTrue);
    final restarted = ThemeController();
    addTearDown(restarted.dispose);
    await restarted.load();
    expect(restarted.mode, ThemeMode.dark);
  });

  test('pending operations are safe after controller disposal', () async {
    final storage = _FailingStorage()..pendingWrite = Completer<void>();
    final theme = ThemeController(storage: storage);
    final saving = theme.setDark(true);
    theme.dispose();
    storage.pendingWrite!.complete();
    expect(await saving, isTrue);
  });

  testWidgets(
    'Account toggles globally, keeps alert form and survives restart',
    (tester) async {
      final auth = FakeAuthService(
        signedIn: true,
        user: AuthUser(id: 1, name: 'Demo Rescuee', email: 'demo@example.com'),
      );
      final theme = ThemeController();
      addTearDown(auth.close);
      addTearDown(theme.dispose);
      await tester.pumpWidget(LigtasApp(auth: auth, themeController: theme));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Room 214');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Medical'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Medical'));
      await tapVisible(tester, find.text('Account'));
      await tester.pumpAndSettle();
      final toggle = find.byType(SwitchListTile);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tapVisible(tester, toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);
      final homeScaffold = find.descendant(
        of: find.byType(HomePage, skipOffstage: false),
        matching: find.byType(Scaffold, skipOffstage: false),
        skipOffstage: false,
      );
      expect(
        tester.widget<Scaffold>(homeScaffold).backgroundColor,
        LigtasColors.darkBackground,
      );
      await tapVisible(tester, find.text('Alert'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Room 214',
      );
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tapVisible(tester, find.text('Account'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      final restarted = ThemeController();
      addTearDown(restarted.dispose);
      await tester.pumpWidget(
        LigtasApp(auth: auth, themeController: restarted),
      );
      await tester.pumpAndSettle();
      expect(restarted.mode, ThemeMode.dark);
      await tapVisible(tester, find.text('Account'));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      await tapVisible(tester, toggle);
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(toggle)).brightness, Brightness.light);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    },
  );

  testWidgets('failed Account save reports failure and restores the switch', (
    tester,
  ) async {
    final auth = FakeAuthService(
      signedIn: true,
      user: const AuthUser(id: 1, name: 'Demo', email: 'demo@example.com'),
    );
    final theme = ThemeController(storage: _FailingStorage(writeFails: true));
    addTearDown(theme.dispose);
    await tester.pumpWidget(LigtasApp(auth: auth, themeController: theme));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Account'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not save appearance. Please try again.'),
      findsOneWidget,
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(theme.mode, ThemeMode.light);
  });

  testWidgets(
    'theme updates a pushed status route and an open dialog in place',
    (tester) async {
      final auth = FakeAuthService(
        signedIn: true,
        user: const AuthUser(id: 1, name: 'Demo', email: 'demo@example.com'),
      );
      final theme = ThemeController();
      final api = RecordingAlertApi();
      addTearDown(theme.dispose);
      addTearDown(api.close);
      await tester.pumpWidget(LigtasApp(auth: auth, themeController: theme));
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final alert = Alert.fromJson({
        'id': 10,
        'facility': 'MCC MAIN',
        'type': 'Medical',
        'location': 'Room 214',
        'status': 'resolved',
        'open': false,
      });
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => AlertStatusPage(alert: alert, api: api),
        ),
      );
      await tester.pumpAndSettle();
      final statusState = tester.state(find.byType(AlertStatusPage));
      final routeContext = tester.element(find.byType(AlertStatusPage));
      showDialog<void>(
        context: routeContext,
        builder: (_) => const AlertDialog(
          title: Text('Confirm'),
          content: Text('Keep this dialog open'),
        ),
      );
      await tester.pumpAndSettle();
      await theme.setDark(true);
      await tester.pumpAndSettle();
      final dialogContext = tester.element(find.byType(AlertDialog));
      expect(Theme.of(dialogContext).brightness, Brightness.dark);
      expect(
        Theme.of(dialogContext).dialogTheme.backgroundColor,
        LigtasColors.darkSurface,
      );
      expect(
        tester.state(find.byType(AlertStatusPage, skipOffstage: false)),
        same(statusState),
      );
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.byType(AlertStatusPage), findsOneWidget);
      await theme.setDark(false);
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(AlertStatusPage))).brightness,
        Brightness.light,
      );
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'status badges remain readable in ${dark ? 'dark' : 'light'} mode',
      (tester) async {
        for (final status in [
          'active',
          'responding',
          'acknowledged',
          'resolved',
          'unknown',
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? LigtasTheme.dark : LigtasTheme.light,
              home: Scaffold(body: LigtasStatusBadge(status: status)),
            ),
          );
          final badge = tester.widget<Container>(
            find.descendant(
              of: find.byType(LigtasStatusBadge),
              matching: find.byType(Container),
            ),
          );
          final fill = (badge.decoration! as BoxDecoration).color!;
          final background = Color.alphaBlend(
            fill,
            dark ? LigtasColors.darkSurface : LigtasColors.surface,
          );
          final text = tester.widget<Text>(find.byType(Text));
          final luminances = [
            background.computeLuminance(),
            text.style!.color!.computeLuminance(),
          ]..sort();
          expect(
            (luminances.last + .05) / (luminances.first + .05),
            greaterThanOrEqualTo(4.5),
            reason: status,
          );
        }
      },
    );

    testWidgets('major screens use ${dark ? 'dark' : 'light'} surfaces', (
      tester,
    ) async {
      final api = RecordingAlertApi();
      addTearDown(api.close);
      final pages = [
        const LoginPage(),
        const AccountPage(),
        HomePage(api: api),
        AlertStatusPage(
          api: api,
          alert: Alert.fromJson({
            'id': 1,
            'facility': 'MCC MAIN',
            'type': 'Medical',
            'location': 'Room 214',
            'status': 'resolved',
            'open': false,
          }),
        ),
        LocationPickerPage(
          lookup: CampusLocationLookup(),
          initialLocation: ConfirmedLocation(
            latitude: 15.2416,
            longitude: 120.5675,
            source: LocationSource.manualPin,
          ),
          mapBuilder: (_, _) => const Center(child: Text('Map test viewport')),
        ),
      ];
      for (final page in pages) {
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? LigtasTheme.dark : LigtasTheme.light,
            home: page,
          ),
        );
        await tester.pumpAndSettle();
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        final context = tester.element(find.byType(Scaffold));
        expect(
          scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
          dark ? LigtasColors.darkBackground : LigtasColors.background,
        );
        for (final card in tester.elementList(find.byType(LigtasStatusCard))) {
          final container = tester.widget<Container>(
            find
                .descendant(
                  of: find.byWidget(card.widget),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect(
            (container.decoration! as BoxDecoration).color,
            dark ? LigtasColors.darkSurface : LigtasColors.surface,
          );
        }
        expect(tester.takeException(), isNull);
      }
    });
  }
}

class _FailingStorage extends FlutterSecureStorage {
  _FailingStorage({this.readFails = false, this.writeFails = false});

  bool readFails;
  bool writeFails;
  Completer<void>? pendingWrite;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) {
    if (readFails) throw StateError('storage unavailable');
    return super.read(key: key);
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (writeFails) throw StateError('storage unavailable');
    if (pendingWrite != null) await pendingWrite!.future;
    await super.write(key: key, value: value);
  }
}
