import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligtasalert/design/app_theme.dart';
import 'package:ligtasalert/account_page.dart';
import 'package:ligtasalert/alert_status_page.dart';
import 'package:ligtasalert/design/tokens.dart';
import 'package:ligtasalert/design/widgets/alert_card.dart';
import 'package:ligtasalert/design/widgets/secondary_button.dart';
import 'package:ligtasalert/design/widgets/status_badge.dart';
import 'package:ligtasalert/services/alert_api.dart';
import 'package:ligtasalert/services/auth_service.dart';

import 'alert_status_page_test.dart' show FakeAlertApi;

const longName =
    'A rescuee with a very long given name and multiple family names';
const longEmail =
    'rescuee.with.a.very.long.email.address.and.department@a.long.campus.example.edu';
const longFacility =
    'MCC MAIN — North campus emergency assembly and evacuation facility';
const longLocation =
    'Second floor, extended laboratory corridor, beside the east stairwell and accessible exit';

Alert sampleAlert(
  String status, {
  bool timestamps = false,
  bool empty = false,
}) => Alert(
  id: 7,
  userId: 1,
  facility: empty ? '' : longFacility,
  type: empty ? '' : 'Medical',
  location: empty ? '' : longLocation,
  status: status,
  open: status != 'resolved',
  responseSeconds: timestamps ? 12 : null,
  acknowledgedAt: timestamps ? DateTime.utc(2026, 11, 13, 9) : null,
  resolvedAt: timestamps ? DateTime.utc(2026, 11, 13, 10) : null,
);

class PendingAlertApi extends AlertApi {
  final result = Completer<Alert>();
  int calls = 0;

  @override
  Future<Alert> fetchAlert(int id) {
    calls++;
    return result.future;
  }
}

void main() {
  testWidgets('Back returns to the caller and disposes the status timer', (
    tester,
  ) async {
    final api = FakeAlertApi('active');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AlertStatusPage(alert: sampleAlert('active'), api: api),
                ),
              ),
              child: const Text('Open status'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open status'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text('Back'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Back'));
    await tester.pump();
    // Flush the reverse transition and its deferred route disposal separately.
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Open status'), findsOneWidget);
    expect(find.byType(AlertStatusPage, skipOffstage: false), findsNothing);
    final calls = api.pollCount;
    await tester.pump(const Duration(seconds: 60));
    expect(api.pollCount, calls);
    api.close();
  });
  testWidgets(
    'shared alert cards and badges preserve light defaults with dark opt-in',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: LigtasTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  LigtasAlertCard(title: 'Light', status: 'active'),
                  LigtasAlertCard(
                    title: 'Dark',
                    status: 'acknowledged',
                    dark: true,
                  ),
                  LigtasStatusBadge(status: 'Unknown', dark: true),
                ],
              ),
            ),
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Light')).style!.color,
        LigtasColors.textPrimary,
      );
      expect(
        tester.widget<Text>(find.text('Dark')).style!.color,
        LigtasColors.darkTextPrimary,
      );
      expect(
        tester.widget<Text>(find.text('Active')).style!.color,
        LigtasColors.ink,
      );
      expect(
        tester.widget<Text>(find.text('Acknowledged')).style!.color,
        LigtasColors.darkStatusAcknowledgedText,
      );
      expect(
        tester.widget<Text>(find.text('Unknown')).style!.color,
        LigtasColors.darkTextSecondary,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('status uses the shared dark alert card and status badge', (
    tester,
  ) async {
    final api = FakeAlertApi('active');
    await tester.pumpWidget(
      MaterialApp(
        theme: LigtasTheme.dark,
        home: AlertStatusPage(alert: sampleAlert('active'), api: api),
      ),
    );
    expect(find.byType(LigtasAlertCard), findsOneWidget);
    expect(find.byType(LigtasStatusBadge), findsOneWidget);
    final text = tester.widget<Text>(find.text('Active'));
    expect(text.style!.color, const Color(0xFFFCA5A5));
    await tester.pumpWidget(const SizedBox());
    api.close();
  });

  for (final size in [
    const Size(320, 480),
    const Size(375, 667),
    const Size(407, 904),
    const Size(430, 932),
    const Size(667, 320),
  ]) {
    for (final scale in [1.0, 2.0]) {
      for (final account in [true, false]) {
        testWidgets(
          '${account ? 'account' : 'status'} handles long values at $size and ${scale}x text',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final api = FakeAlertApi('active');
            var signedOut = 0;
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData.dark(useMaterial3: true),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: account
                      ? AccountPage(
                          user: const AuthUser(
                            id: 1,
                            name: longName,
                            email: longEmail,
                          ),
                          onSignOut: () => signedOut++,
                        )
                      : AlertStatusPage(alert: sampleAlert('active'), api: api),
                ),
              ),
            );
            for (final text
                in account
                    ? [longName, longEmail]
                    : [longFacility, longLocation]) {
              await tester.ensureVisible(find.text(text));
              await tester.pump(const Duration(milliseconds: 100));
              expect(
                tester
                    .renderObject<RenderParagraph>(find.text(text))
                    .didExceedMaxLines,
                isFalse,
              );
              expect(
                tester.getSize(find.text(text)).width,
                lessThanOrEqualTo(size.width),
              );
              expect(tester.takeException(), isNull);
            }
            final button = find.byType(LigtasSecondaryButton);
            await tester.ensureVisible(button);
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
            if (account) {
              await tester.tap(find.text('Sign out'));
              await tester.pump(const Duration(milliseconds: 100));
              expect(signedOut, 1);
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            api.close();
          },
        );
      }
    }
  }

  for (final status in [
    'active',
    'responding',
    'acknowledged',
    'resolved',
    'unknown status requiring an unusually long descriptive label',
  ]) {
    testWidgets('status $status is readable and preserves its raw value', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = FakeAlertApi(status);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 480),
              textScaler: TextScaler.linear(2),
            ),
            child: AlertStatusPage(alert: sampleAlert(status), api: api),
          ),
        ),
      );
      final badge = tester.widget<LigtasStatusBadge>(
        find.byType(LigtasStatusBadge),
      );
      expect(badge.status, status);
      expect(
        find.text('Updating automatically...'),
        status == 'resolved' ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      api.close();
    });
  }

  for (final user in [null, const AuthUser(id: 1, name: '', email: '')]) {
    testWidgets('missing account fields are explicitly unavailable ($user)', (
      tester,
    ) async {
      await tester.pumpWidget(MaterialApp(home: AccountPage(user: user)));
      expect(find.text('Name unavailable'), findsOneWidget);
      expect(find.text('Email unavailable'), findsOneWidget);
      expect(find.text('Kept on file with your facility'), findsNothing);
      expect(find.text('Default room'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'only supplied acknowledgement and resolution timestamps are shown',
    (tester) async {
      final api = FakeAlertApi('resolved');
      await tester.pumpWidget(
        MaterialApp(
          home: AlertStatusPage(
            alert: sampleAlert('resolved', timestamps: true),
            api: api,
          ),
        ),
      );
      expect(find.text('Acknowledged at'), findsOneWidget);
      expect(find.text('Resolved at'), findsOneWidget);
      expect(find.text('12s'), findsOneWidget);
      expect(find.text('Created at'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  testWidgets('unavailable alert strings are labelled without inventing data', (
    tester,
  ) async {
    final api = FakeAlertApi('active');
    await tester.pumpWidget(
      MaterialApp(
        home: AlertStatusPage(
          alert: sampleAlert('active', empty: true),
          api: api,
        ),
      ),
    );
    expect(find.text('Not provided'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    api.close();
  });

  testWidgets(
    'connection warning clears after recovery without changing backoff',
    (tester) async {
      final api = FakeAlertApi('active', shouldFail: true);
      await tester.pumpWidget(
        MaterialApp(
          home: AlertStatusPage(alert: sampleAlert('active'), api: api),
        ),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.textContaining('Lost connection'), findsOneWidget);
      api.shouldFail = false;
      // The first failed poll retries after 5 s, so the recovery poll lands at
      // t=10, not t=15.
      await tester.pump(const Duration(seconds: 4));
      expect(api.pollCount, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Lost connection'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(api.pollCount, 3);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  testWidgets('slow polls never overlap and resolution stops further polling', (
    tester,
  ) async {
    final api = PendingAlertApi();
    await tester.pumpWidget(
      MaterialApp(
        home: AlertStatusPage(alert: sampleAlert('active'), api: api),
      ),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(api.calls, 1);
    await tester.pump(const Duration(seconds: 60));
    expect(api.calls, 1);
    api.result.complete(sampleAlert('resolved'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    expect(api.calls, 1);
    expect(find.text('Updating automatically...'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    api.close();
  });
}
